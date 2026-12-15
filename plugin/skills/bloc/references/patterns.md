# Common Patterns

## Adding a New Feature with Bloc or Cubit

The feature folder layout (`bloc/` or `cubit/`, `view/`, barrel file) and the mirrored `test/`
tree are the VGE standard `architecture/architecture.md`. Read it before creating the folders.
Whether the bloc folder gets its own barrel file is `architecture/barrel_files.md`.

Bloc-specific steps on top of that layout:

1. Define events as a sealed class with event subclasses (Bloc only)
1. Define state as a sealed or single class with Equatable
1. Inject the repository through the Bloc/Cubit constructor
1. Provide the Bloc/Cubit in the page with `BlocProvider` and consume it in the view with `BlocBuilder`
1. Write a `blocTest` for every event handler (Bloc) or public method (Cubit) and state transition
