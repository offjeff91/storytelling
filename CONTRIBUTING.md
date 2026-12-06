# Contributing to storytelling

Thanks for wanting to help. storytelling is small on purpose: no
dependencies, one script beside a class, the words in YAML. Contributions
that keep it that way are the easiest to welcome.

## Ways to help

- **Try it and tell us.** Point it at one of your own classes and
  [open an issue](https://github.com/offjeff91/storytelling/issues) with
  what read well, what was confusing, or the story you wished it could
  tell.
- **Report a bug.** Include the script, the YAML, what you read and what
  you expected to read. A failing test is the best bug report.
- **Fix the words.** Typos, unclear README sections and better examples
  are all welcome.
- **Add an example.** A one-file example like
  [`examples/coffee_shop.rb`](examples/coffee_shop.rb), from another
  domain, with its words after `__END__`.
- **Write a recorder.** Any object with `record(subject)` is a recorder;
  see `lib/storytelling/recorders/` for the ones that ship.

For anything bigger, such as a new keyword in the script or a change to
the YAML layout, open an issue first so we can agree on the shape before
you write the code.

## Getting set up

You need Ruby 3.2 or newer (the running story lives in fiber storage).

```sh
git clone https://github.com/offjeff91/storytelling
cd storytelling
bundle install
bundle exec rake test     # the tests
bundle exec standardrb .  # style
ruby examples/coffee_shop.rb
```

## Making a change

1. Fork the repository and create a branch from `main`.
2. Add or change a test in `test/` that shows the change. Tests use
   Minitest; a test's YAML sits beside it with the same name
   (`convention_test.rb` reads `convention_test.en.yml`).
3. Keep `bundle exec rake test` and `bundle exec standardrb .` passing.
4. Update the README when behavior a user can see changes.
5. Open a pull request saying what changed and why. Small pull requests
   with a test get merged fastest.

## Principles to keep

These come from the README's design decisions:

- **The classes stay plain.** All the telling lives in the script, never
  inside the class told.
- **The YAML looks like the script.** Every key is a word in the script.
- **Raw values, words later.** The record keeps values; words apply when
  it is read.
- **Warn early.** Mistakes surface when the script loads, not later in
  silence.
- **Telling never breaks the work.** Errors go on as they were; a failing
  recorder only warns.
- **No runtime dependencies.**

## License

By contributing, you agree that your contributions are licensed under the
[MIT License](LICENSE).
