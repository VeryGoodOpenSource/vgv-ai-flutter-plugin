# Testing

## `blocTest()` Parameters

| Parameter | Type                  | Purpose                                       |
| --------- | --------------------- | --------------------------------------------- |
| `build`   | `() => Bloc/Cubit`    | Creates the Bloc/Cubit under test             |
| `act`     | `(bloc) => void`      | Interacts with the Bloc/Cubit                 |
| `expect`  | `() => List<State>`   | Expected states emitted (in order)            |
| `seed`    | `() => State`         | Initial state before `act`                    |
| `setUp`   | `() => void`          | Runs before `build`                           |
| `verify`  | `(bloc) => void`      | Additional verifications after `expect`       |
| `errors`  | `() => List<Matcher>` | Expected errors thrown                        |
| `wait`    | `Duration`            | Wait duration before asserting (for debounce) |

Group `blocTest`s inside the class group: by event name for a Bloc, by method name for a Cubit
(VGE `development/testing/testing_overview.md`, "Split your tests by groups").

## Cubit Test Example

```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:my_app/counter/counter.dart';

void main() {
  group(CounterCubit, () {
    test('initial state is 0', () {
      expect(CounterCubit().state, equals(0));
    });

    group('increment', () {
      blocTest<CounterCubit, int>(
        'emits [1] when called',
        build: CounterCubit.new,
        act: (cubit) => cubit.increment(),
        expect: () => [1],
      );

      blocTest<CounterCubit, int>(
        'emits [2] when called from 1',
        build: CounterCubit.new,
        seed: () => 1,
        act: (cubit) => cubit.increment(),
        expect: () => [2],
      );
    });
  });
}
```

## Bloc Test Example

```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:my_app/todos/todos.dart';

class _MockTodoRepository extends Mock implements TodoRepository {}

void main() {
  group(TodosBloc, () {
    late TodoRepository todoRepository;

    setUp(() {
      todoRepository = _MockTodoRepository();
    });

    group(TodosSubscriptionRequested, () {
      blocTest<TodosBloc, TodosState>(
        'emits [loading, success] when repository returns todos',
        setUp: () {
          when(() => todoRepository.getTodos())
              .thenAnswer((_) async => [Todo(id: '1', title: 'Test')]);
        },
        build: () => TodosBloc(todoRepository: todoRepository),
        act: (bloc) => bloc.add(const TodosSubscriptionRequested()),
        expect: () => [
          const TodosState(status: TodosStatus.loading),
          isA<TodosState>()
              .having((s) => s.status, 'status', TodosStatus.success)
              .having((s) => s.todos, 'todos', hasLength(1)),
        ],
        verify: (_) {
          verify(() => todoRepository.getTodos()).called(1);
        },
      );

      blocTest<TodosBloc, TodosState>(
        'emits [loading, failure] when repository throws',
        setUp: () {
          when(() => todoRepository.getTodos()).thenThrow(Exception('oops'));
        },
        build: () => TodosBloc(todoRepository: todoRepository),
        act: (bloc) => bloc.add(const TodosSubscriptionRequested()),
        expect: () => [
          const TodosState(status: TodosStatus.loading),
          isA<TodosState>()
              .having((s) => s.status, 'status', TodosStatus.failure),
        ],
      );
    });
  });
}
```

## Mocking Dependencies

```dart
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:my_app/todos/todos.dart';

// Private mock, one per test file
class _MockTodoRepository extends Mock implements TodoRepository {}

void main() {
  group(TodosBloc, () {
    late TodoRepository repository;

    // Register fallback for custom types
    setUpAll(() {
      registerFallbackValue(Todo(id: '', title: ''));
    });

    setUp(() {
      repository = _MockTodoRepository();

      // Stub methods
      when(() => repository.getTodos()).thenAnswer((_) async => []);
      when(() => repository.addTodo(any())).thenAnswer((_) async {});
    });

    group(TodosSubscriptionRequested, () {
      blocTest<TodosBloc, TodosState>(
        'loads todos without deleting any',
        build: () => TodosBloc(todoRepository: repository),
        act: (bloc) => bloc.add(const TodosSubscriptionRequested()),
        verify: (_) {
          // Verify calls
          verify(() => repository.getTodos()).called(1);
          verifyNever(() => repository.deleteTodo(any()));
        },
      );
    });
  });
}
```

## Testing Widget Integration

A View test with a mocked bloc is the VGE standard `development/ui/widgets.md`. Read it before
writing one. Bloc-specific parts:

- Mock the bloc with `MockBloc<Event, State>` (or `MockCubit<State>`) from `package:bloc_test`,
  as a private `_Mock` class
- Stub `bloc.state` with `when(() => bloc.state).thenReturn(...)` before `pumpApp`
- Provide the mock with `BlocProvider.value`

```dart
class _MockTodosBloc extends MockBloc<TodosEvent, TodosState>
    implements TodosBloc {}

// in the test
when(() => todosBloc.state).thenReturn(
  const TodosState(status: TodosStatus.loading),
);
await tester.pumpApp(
  BlocProvider.value(value: todosBloc, child: const TodosView()),
);
```
