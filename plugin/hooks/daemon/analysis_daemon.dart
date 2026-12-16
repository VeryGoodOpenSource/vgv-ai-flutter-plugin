// A persistent Dart analysis daemon for the analyze.sh PostToolUse hook.
//
// It owns one `dart language-server --protocol=lsp` process for a project root and keeps
// it warm for the life of a session, so the hook asks a running analyzer for a file's
// diagnostics instead of cold-starting `dart analyze` on every edit. The analyzer, the
// `analysis_options.yaml` and any analyzer plugins are identical to `dart analyze`, so the
// diagnostics are identical; only the startup cost is paid once instead of per edit.
//
// It exposes a loopback-only HTTP endpoint guarded by a random bearer token:
//   GET  /health              -> {ready, analyzing, dartVersion, uptime, root}
//   POST /analyze {"file":..} -> {ok, fatal, text, diagnostics:[...]}
//   POST /format  {"file":..} -> {ok, changed}        (optional, used by a later phase)
//
// Usage: analysis_daemon <project-root> <registry-file>
//
// The registry file is written atomically as {pid, port, token, root, dartVersion,
// startedAt} and removed on exit. analyze.sh computes its path (a hash of the root) and
// passes it in, so this program needs no hashing dependency. Everything here is
// best-effort: if anything goes wrong the hook falls back to `dart analyze`, so a crash
// can never make the hook worse than the status quo.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('usage: analysis_daemon <project-root> <registry-file>');
    exitCode = 64;
    return;
  }
  final root = Directory(args[0]).absolute.path;
  final registryFile = args[1];

  // If a live daemon already owns this registry file, stand aside. The pidfile is the
  // lock that lets several sessions or worktrees on the same root share one daemon.
  if (_registryIsLive(registryFile)) {
    return;
  }

  final daemon = AnalysisDaemon(root: root, registryFile: registryFile);
  await daemon.run();
}

bool _registryIsLive(String registryFile) {
  try {
    final file = File(registryFile);
    if (!file.existsSync()) return false;
    final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final pid = data['pid'];
    if (pid is! int) return false;
    // Signal 0 does not kill; it only reports whether the process is alive.
    return Process.runSync('kill', ['-0', '$pid']).exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// Severity codes as published by the language server.
const _severityError = 1;
const _severityWarning = 2;

class AnalysisDaemon {
  AnalysisDaemon({required this.root, required this.registryFile})
      : token = _randomToken(),
        startedAt = DateTime.now();

  final String root;
  final String registryFile;
  final String token;
  final DateTime startedAt;

  static const _idleTimeout = Duration(minutes: 30);
  static const _versionCheckInterval = Duration(minutes: 5);
  static const _analyzeTimeout = Duration(seconds: 20);
  static const _diagnosticsDebounce = Duration(milliseconds: 250);

  late HttpServer _httpServer;
  Process? _server;
  String _dartVersion = '';

  final _ready = Completer<void>();
  bool _analyzing = true;
  var _restarts = 0;

  int _nextId = 1;
  final _pending = <int, Completer<Map<String, dynamic>>>{};

  // The language server's current version number for each open document.
  final _openVersions = <String, int>{};
  // The most recent diagnostics published for each document URI.
  final _latestDiagnostics = <String, List<Map<String, dynamic>>>{};
  // Callers waiting for the next settled diagnostics for a URI.
  final _diagnosticWaiters = <String, List<Completer<List<Map<String, dynamic>>>>>{};
  final _debounceTimers = <String, Timer>{};

  Timer? _idleTimer;
  final _incoming = <int>[];

  Future<void> run() async {
    _dartVersion = await _readDartVersion();
    if (_dartVersion.isEmpty) return;

    _httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    await _writeRegistry();

    _startIdleTimer();
    Timer.periodic(_versionCheckInterval, (_) => _checkVersion());

    // Clean up the registry file on the common exit paths.
    ProcessSignal.sigint.watch().listen((_) => _shutdown(0));
    ProcessSignal.sigterm.watch().listen((_) => _shutdown(0));

    await _startLanguageServer();

    await for (final request in _httpServer) {
      _startIdleTimer();
      unawaited(_handleHttp(request));
    }
  }

  Future<void> _startLanguageServer() async {
    _server = await Process.start(
      'dart',
      ['language-server', '--protocol=lsp', '--client-id=vgv-ai-flutter-plugin'],
    );
    _server!.stdout.listen(_onServerData, onDone: _onServerExit);
    unawaited(_server!.stderr.drain<void>());

    unawaited(_sendRequest('initialize', {
      'processId': pid,
      'rootUri': Uri.directory(root).toString(),
      'capabilities': {
        'window': {'workDoneProgress': true},
        'textDocument': {
          'publishDiagnostics': {'relatedInformation': false},
        },
      },
      'workspaceFolders': [
        {'uri': Uri.directory(root).toString(), 'name': 'root'},
      ],
    }).then((_) {
      _sendNotification('initialized', {});
    }));

    // If the server never reports progress, mark ready after a grace period so /analyze
    // does not block forever on a quiet startup.
    Timer(const Duration(seconds: 90), () {
      _analyzing = false;
      if (!_ready.isCompleted) _ready.complete();
    });
  }

  void _onServerExit() {
    if (_restarts >= 1) {
      // A second crash: give up and let the hook fall back to `dart analyze`.
      _shutdown(0);
      return;
    }
    _restarts++;
    _openVersions.clear();
    unawaited(_startLanguageServer());
  }

  // ---- LSP framing ----------------------------------------------------------

  void _onServerData(List<int> data) {
    _incoming.addAll(data);
    while (true) {
      final headerEnd = _indexOfDoubleCrlf(_incoming);
      if (headerEnd < 0) return;
      final header = utf8.decode(_incoming.sublist(0, headerEnd));
      final match =
          RegExp(r'Content-Length:\s*(\d+)', caseSensitive: false).firstMatch(header);
      final bodyStart = headerEnd + 4;
      if (match == null) {
        _incoming.removeRange(0, bodyStart);
        continue;
      }
      final length = int.parse(match.group(1)!);
      if (_incoming.length < bodyStart + length) return;
      final body = _incoming.sublist(bodyStart, bodyStart + length);
      _incoming.removeRange(0, bodyStart + length);
      try {
        _handleMessage(jsonDecode(utf8.decode(body)) as Map<String, dynamic>);
      } catch (_) {
        // Ignore anything we cannot parse; the next frame may still be valid.
      }
    }
  }

  static int _indexOfDoubleCrlf(List<int> buffer) {
    for (var i = 0; i + 3 < buffer.length; i++) {
      if (buffer[i] == 13 &&
          buffer[i + 1] == 10 &&
          buffer[i + 2] == 13 &&
          buffer[i + 3] == 10) {
        return i;
      }
    }
    return -1;
  }

  void _handleMessage(Map<String, dynamic> message) {
    final method = message['method'];
    final id = message['id'];

    if (method != null && id != null) {
      _handleServerRequest(id, method as String, message['params']);
      return;
    }
    if (method != null) {
      _handleServerNotification(method as String, message['params']);
      return;
    }
    if (id is int) {
      final completer = _pending.remove(id);
      if (completer != null && !completer.isCompleted) {
        // Complete with the whole message; the 'result' field may be a Map (initialize) or
        // a List (textDocument/formatting edits), so callers read it themselves.
        completer.complete(message);
      }
    }
  }

  void _handleServerRequest(Object id, String method, Object? params) {
    // The server stalls silently if a request goes unanswered, so always reply.
    Object? result;
    if (method == 'workspace/configuration') {
      final items = (params is Map && params['items'] is List)
          ? (params['items'] as List).length
          : 1;
      result = List.generate(items, (_) => <String, dynamic>{});
    } else {
      // window/workDoneProgress/create, client/registerCapability, and the rest are
      // acknowledged with a null result.
      result = null;
    }
    _sendRaw({'jsonrpc': '2.0', 'id': id, 'result': result});
  }

  void _handleServerNotification(String method, Object? params) {
    if (method == r'$/progress') {
      final value = (params is Map) ? params['value'] : null;
      final kind = (value is Map) ? value['kind'] : null;
      if (kind == 'begin') {
        _analyzing = true;
      } else if (kind == 'end') {
        _analyzing = false;
        if (!_ready.isCompleted) _ready.complete();
      }
      return;
    }
    if (method == 'textDocument/publishDiagnostics' && params is Map) {
      final uri = params['uri'] as String?;
      if (uri == null) return;
      final diagnostics = (params['diagnostics'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();
      _onPublishDiagnostics(uri, diagnostics);
    }
  }

  void _onPublishDiagnostics(String uri, List<Map<String, dynamic>> diagnostics) {
    _latestDiagnostics[uri] = diagnostics;
    // Debounce bursts (the server often clears then republishes) so a caller sees the
    // settled result rather than an intermediate empty one.
    _debounceTimers[uri]?.cancel();
    _debounceTimers[uri] = Timer(_diagnosticsDebounce, () {
      final waiters = _diagnosticWaiters.remove(uri);
      if (waiters == null) return;
      for (final waiter in waiters) {
        if (!waiter.isCompleted) waiter.complete(_latestDiagnostics[uri] ?? const []);
      }
    });
  }

  Future<Map<String, dynamic>> _sendRequest(
    String method,
    Map<String, dynamic> params,
  ) {
    final id = _nextId++;
    final completer = Completer<Map<String, dynamic>>();
    _pending[id] = completer;
    _sendRaw({'jsonrpc': '2.0', 'id': id, 'method': method, 'params': params});
    return completer.future;
  }

  void _sendNotification(String method, Map<String, dynamic> params) {
    _sendRaw({'jsonrpc': '2.0', 'method': method, 'params': params});
  }

  void _sendRaw(Map<String, dynamic> message) {
    final server = _server;
    if (server == null) return;
    final body = utf8.encode(jsonEncode(message));
    server.stdin.add(utf8.encode('Content-Length: ${body.length}\r\n\r\n'));
    server.stdin.add(body);
  }

  // ---- Analysis -------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _analyze(String path) async {
    await _ready.future;
    final absolute = File(path).absolute.path;
    final uri = Uri.file(absolute).toString();
    final text = await File(absolute).readAsString();

    final completer = Completer<List<Map<String, dynamic>>>();
    (_diagnosticWaiters[uri] ??= []).add(completer);

    final version = (_openVersions[uri] ?? 0) + 1;
    _openVersions[uri] = version;
    if (version == 1) {
      _sendNotification('textDocument/didOpen', {
        'textDocument': {
          'uri': uri,
          'languageId': 'dart',
          'version': version,
          'text': text,
        },
      });
    } else {
      _sendNotification('textDocument/didChange', {
        'textDocument': {'uri': uri, 'version': version},
        'contentChanges': [
          {'text': text},
        ],
      });
    }

    return completer.future.timeout(
      _analyzeTimeout,
      onTimeout: () => _latestDiagnostics[uri] ?? const [],
    );
  }

  // ---- HTTP -----------------------------------------------------------------

  Future<void> _handleHttp(HttpRequest request) async {
    final response = request.response;
    try {
      final authorized =
          request.headers.value('authorization') == 'Bearer $token';
      if (!authorized) {
        response.statusCode = HttpStatus.forbidden;
        await response.close();
        return;
      }

      final path = request.uri.path;
      if (request.method == 'GET' && path == '/health') {
        await _writeJson(response, {
          'ready': _ready.isCompleted,
          'analyzing': _analyzing,
          'dartVersion': _dartVersion,
          'uptime': DateTime.now().difference(startedAt).inSeconds,
          'root': root,
        });
      } else if (request.method == 'POST' && path == '/analyze') {
        await _handleAnalyzeRequest(request, response);
      } else if (request.method == 'POST' && path == '/format') {
        await _handleFormatRequest(request, response);
      } else {
        response.statusCode = HttpStatus.notFound;
        await response.close();
      }
    } catch (_) {
      try {
        response.statusCode = HttpStatus.internalServerError;
        await response.close();
      } catch (_) {}
    }
  }

  Future<void> _handleAnalyzeRequest(
    HttpRequest request,
    HttpResponse response,
  ) async {
    final file = await _readFileField(request);
    if (file == null) {
      response.statusCode = HttpStatus.badRequest;
      await response.close();
      return;
    }
    final diagnostics = await _analyze(file);
    final rendered = diagnostics.map((d) => _renderDiagnostic(file, d)).toList();
    final fatal = diagnostics.any((d) {
      final severity = d['severity'];
      return severity == _severityError || severity == _severityWarning;
    });
    await _writeJson(response, {
      'ok': true,
      'fatal': fatal,
      'text': rendered.map((d) => d['line']).join('\n'),
      'diagnostics': rendered.map((d) => d['structured']).toList(),
    });
  }

  Future<void> _handleFormatRequest(
    HttpRequest request,
    HttpResponse response,
  ) async {
    final file = await _readFileField(request);
    if (file == null) {
      response.statusCode = HttpStatus.badRequest;
      await response.close();
      return;
    }
    final absolute = File(file).absolute.path;
    final uri = Uri.file(absolute).toString();
    // Ensure the server knows the document before requesting edits.
    await _analyze(absolute);
    final result = await _sendRequest('textDocument/formatting', {
      'textDocument': {'uri': uri},
      'options': {'tabSize': 2, 'insertSpaces': true},
    });
    final edits = result['result'];
    var changed = false;
    if (edits is List && edits.isNotEmpty) {
      changed = _applyFullTextEdits(absolute, edits);
      if (changed) {
        _openVersions[uri] = (_openVersions[uri] ?? 0) + 1;
      }
    }
    await _writeJson(response, {'ok': true, 'changed': changed});
  }

  bool _applyFullTextEdits(String path, List<dynamic> edits) {
    // `dart format` returns a single edit spanning the whole document.
    for (final edit in edits) {
      if (edit is Map && edit['newText'] is String) {
        File(path).writeAsStringSync(edit['newText'] as String);
        return true;
      }
    }
    return false;
  }

  Future<String?> _readFileField(HttpRequest request) async {
    try {
      final payload = jsonDecode(await utf8.decoder.bind(request).join());
      if (payload is Map && payload['file'] is String) {
        return payload['file'] as String;
      }
    } catch (_) {}
    return null;
  }

  Map<String, Object?> _renderDiagnostic(String file, Map<String, dynamic> d) {
    final range = (d['range'] as Map?) ?? const {};
    final start = (range['start'] as Map?) ?? const {};
    final line = ((start['line'] as int?) ?? 0) + 1;
    final column = ((start['character'] as int?) ?? 0) + 1;
    final severity = d['severity'];
    final label = severity == _severityError
        ? 'error'
        : severity == _severityWarning
            ? 'warning'
            : 'info';
    final message = (d['message'] as String?)?.trim() ?? '';
    final code = (d['code'] ?? '').toString();
    return {
      'line': '  $label • $message • $file:$line:$column • $code',
      'structured': {
        'severity': label,
        'line': line,
        'col': column,
        'code': code,
        'message': message,
      },
    };
  }

  Future<void> _writeJson(HttpResponse response, Map<String, dynamic> body) async {
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode(body));
    await response.close();
  }

  // ---- Lifecycle ------------------------------------------------------------

  void _startIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(_idleTimeout, () => _shutdown(0));
  }

  Future<void> _checkVersion() async {
    final current = await _readDartVersion();
    if (current.isNotEmpty && current != _dartVersion) {
      _shutdown(0);
    }
  }

  Future<String> _readDartVersion() async {
    try {
      final result = await Process.run('dart', ['--version']);
      final text = '${result.stdout}${result.stderr}';
      final match = RegExp(r'\d+\.\d+\.\d+').firstMatch(text);
      return match?.group(0) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _writeRegistry() async {
    final file = File(registryFile);
    await file.parent.create(recursive: true);
    final temp = File('$registryFile.${pid}.tmp');
    await temp.writeAsString(jsonEncode({
      'pid': pid,
      'port': _httpServer.port,
      'token': token,
      'root': root,
      'dartVersion': _dartVersion,
      'startedAt': startedAt.toIso8601String(),
    }));
    await temp.rename(registryFile);
  }

  Never _shutdown(int code) {
    try {
      final file = File(registryFile);
      if (file.existsSync()) file.deleteSync();
    } catch (_) {}
    try {
      _server?.kill();
    } catch (_) {}
    exit(code);
  }

  static String _randomToken() {
    final random = Random.secure();
    return List.generate(32, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
  }
}
