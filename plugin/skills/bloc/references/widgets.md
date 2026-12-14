# Flutter Widgets

| Widget               | Purpose                                                      |
| -------------------- | ------------------------------------------------------------ |
| `BlocProvider`       | Creates and provides a Bloc/Cubit to the subtree             |
| `BlocBuilder`        | Rebuilds widget when state changes                           |
| `BlocListener`       | Executes side effects (navigation, snackbar) on state change |
| `BlocConsumer`       | Combines `BlocBuilder` + `BlocListener`                      |
| `BlocSelector`       | Rebuilds only when a selected property changes               |
| `MultiBlocProvider`  | Provides multiple Blocs/Cubits without nesting               |
| `MultiBlocListener`  | Registers multiple listeners without nesting                 |
| `RepositoryProvider` | Provides a repository to the subtree                         |

## Context Extensions

| Extension                | Purpose                                    | Rebuilds?       |
| ------------------------ | ------------------------------------------ | --------------- |
| `context.read<T>()`      | Access Bloc/Cubit instance (one-time read) | No              |
| `context.watch<T>()`     | Access Bloc/Cubit and subscribe to changes | Yes             |
| `context.select<T, R>()` | Subscribe to a specific state property     | Yes (selective) |

- Use `context.read` in callbacks (`onPressed`, `onTap`, `initState`)
- Use `context.watch` or `BlocBuilder` in `build` methods
- Never use `context.watch` outside of `build`

## Page/View Pattern

The Page/View split, the `@visibleForTesting` View constructor, and the View test with a mocked
bloc are the VGE standard `development/ui/widgets.md`. Read it before writing a page.

Bloc-specific additions on top of it:

- Dispatch the initial event in `create` with a cascade
- Consume each state in the View with `BlocBuilder` and an exhaustive `switch`; how to model those
  states is `development/state_management/bloc_state_handling.md`

```dart
BlocProvider(
  create: (context) => TodosBloc(
    todoRepository: context.read<TodoRepository>(),
  )..add(const TodosSubscriptionRequested()),
  child: const TodosView(),
);
```
