# storytelling

Your code tells what it did, in plain English, and the classes don't
change at all.

You write a short **script** beside a class: which method is the story,
which methods are its steps, and which value picks each line. The words
go in a **YAML** file laid out like the script. Every call then leaves a
story you can print, log or save, and `narrate` sums them all up.

It was written for [tiny_agent](https://github.com/offjeff91/tiny-agent),
which tells each question an LLM agent answered. It has no dependencies.

> **Young, and built with an AI coding agent.** See
> [How it was built](#how-it-was-built) before you depend on it.

**Contents:**
[See it](#see-it) ·
[The script](#the-script) ·
[The words](#the-words) ·
[Reading a story](#reading-a-story) ·
[Narrate many](#narrate-many) ·
[Where stories go](#where-stories-go) ·
[One file](#one-file) ·
[Rails](#rails) ·
[When something is off](#when-something-is-off) ·
[Just watch](#just-watch) ·
[Under the script](#under-the-script) ·
[How it was built](#how-it-was-built) ·
[Running the tests](#running-the-tests) ·
[Contributing](#contributing) ·
[License](#license)

## See it

```sh
ruby examples/coffee_shop.rb
```

A whole coffee shop in one file: each order pays, then makes each drink.
The `Order` class knows nothing about storytelling. This is what it prints:

```
Order for Ana, $6.3
Served: latte, espresso.

1. Charged $6.3 (51 ms).
2. Made the latte (101 ms).
3. Made the espresso (51 ms).

Took 203 ms; drinks asked: 2, charged: $6.3.

Order for Bruno, $4.2
The card was declined; nothing was made.

1. The card was declined for $4.2.

Took 51 ms; drinks asked: 0.

Order for Carla, $7.3
Served only: cappuccino.

1. Charged $7.3 (51 ms).
2. Made the cappuccino (101 ms).
3. No milk left for the latte.

Took 152 ms; drinks asked: 2, charged: $7.3.

Order for Davi
Failed: ArgumentError: tea is not on the menu

Took 0 ms; drinks asked: 0.

In total: 4 orders, 407 ms, charged $13.6.
```

Every story has the same shape: a **header**, then one numbered line per
**step**, then a **footer**. The last line is the **narration**.

## The script

The class, as plain as it gets:

```ruby
class Order
  def initialize(customer, drinks, counter:)
    @customer = customer
    @total = drinks.sum { |name| MENU.fetch(name, 0) }
    # ...
  end

  def call         # pays, makes each drink, returns Served(status:, drinks:)

  private

  def pay(amount)  # returns Payment(status:, amount:, charged:)
  def make(name)   # returns Drink(status:, name:, seconds:)
end
```

And the script that tells it, from outside:

```ruby
Storytelling.tell Order do
  story_for :call, keep: [:customer, :total], header: true, footer: true do
    ending by: :status

    step :pay, by: :status
    step :make, by: :status

    total_of pay: :charged
  end
end
```

Line by line:

| Line | What it does |
|---|---|
| `Storytelling.tell Order do` | Tells the `Order` class. Its methods are wrapped from outside; the class has no line of telling. |
| `story_for :call` | Each `call` is one story: it starts when `call` starts and ends when it returns or raises. An error is told, then raised again. |
| `keep: [:customer, :total]` | Copies these values when the story starts: the object's method of that name, or else its `@customer` instance variable. Use them as `%{customer}` in the words; a saved story still has them. A missing one is `nil`. |
| `header: true, footer: true` | The story has the `header:` and `footer:` lines from the YAML. |
| `ending by: :status` | The ending line is picked by the `status` of what `call` returned (`ok`, `partly`...), or `error` when it raised. |
| `step :pay, by: :status` | Each call to `pay` while the story runs is a numbered line, picked by the `status` of what `pay` returned. Without `by:`, the step has one line. |
| `total_of pay: :charged` | Adds up `charged` over every `pay` call: `%{chronicle.charged}` in the story, `%{total.charged}` in the narration. `Data` values add member by member. |

A script naming a method the class lacks raises `ArgumentError` when it
loads, not later in silence.

## The words

The YAML is laid out like the script: the story's method, and inside it
everything told of it.

```yaml
call:
  header:
    - "Order for %{customer}[, $%{total}]"
    - "%{ending}"
  footer:
    - "[Took %{took}; ]drinks asked: %{calls.make}[, charged: $%{chronicle.charged}]."
  ending by status:
    ok: "Served: %{drinks}."
    partly: "Served only: %{drinks}."
    declined: "The card was declined; nothing was made."
    error: "Failed: %{error}"
    running: "Still making."

  pay:
    by status:
      paid: "Charged $%{amount} (%{took})."
      declined: "The card was declined for $%{amount}."

  make:
    by status:
      made: "Made the %{name} (%{took})."
      no_milk: "No milk left for the %{name}."

narration:
  last line: "In total: %{count} orders, %{took}, charged $%{total.charged}."
  when none: "No orders today."
```

There are only four kinds of key:

| Kind | Examples | Means |
|---|---|---|
| A method's name | `call`, `pay`, `make` | The story, or one of its steps. |
| `by <field>` | `by status` | Which member of the value picks the line; matches `by:` in the script. |
| A value | `paid`, `declined`, `ok` | The line for that value. `other` is the line for any value not listed. |
| The gem's words | `header`, `footer`, `ending`, `narration`, `last line`, `when none` | Where in the story a line goes. |

What `%{...}` can say:

| Part | Where | What it is |
|---|---|---|
| `%{amount}`, `%{name}`... | anywhere | A member of that call's value (the step's, or the story's for the ending). |
| `%{customer}` | anywhere | A value named in `keep:`. |
| `%{took}`, `%{error}`, `%{args}` | anywhere | The time taken, the error, the step's arguments. |
| `%{ending}` | header, footer | The ending line. |
| `%{calls.make}` | header, footer | How many times a step was called. |
| `%{chronicle.charged}` | header, footer | Any method of the story's record, totals included. |
| `%{count}`, `%{total.charged}` | narration | How many stories, and a total over all of them. |

A dotted part reads further in, through arrays: `%{tool_calls.name}` is
every tool call's name, joined by commas. A part in `[brackets]` is left
out when a value in it is nil, zero or empty, which is why Davi's header
has no price. Integers read with commas; long strings are cut to 200
characters.

The file is found by name: `order_story.rb` reads `order_story.en.yml`
beside it, or else the YAML after the script file's `__END__`.

## Reading a story

```ruby
order = Order.new("Ana", %w[latte espresso], counter:)
order.call

puts order.story            # the text above: a String
order.story.told            # the record behind it, the chronicle
order.story.told.customer   # => "Ana"
order.story.told.charged    # => 6.3
order.story.told.steps      # each call: name, args, value, duration
```

The record keeps raw values, not text. The words apply when the story is
read, so after editing the YAML, old saved stories read the new way.

## Narrate many

A `narration:` section in the YAML gives the class's top-level namespace a
`narrate` method:

```ruby
narration = CoffeeShop.narrate do
  orders.each { |customer, drinks| CoffeeShop::Order.new(customer, drinks, counter:).call }
end

puts narration              # every story, then the last line
narration.stories           # each story's text
narration.value             # what the block returned
narration.total(:charged)   # => 13.6
```

The code inside the block does not know it is heard. Each thread or
request hears only its own work, and `narrate` blocks can nest.

## Where stories go

Set at boot, apart from the script, by the class told or by the
`narrate` owner:

```ruby
Storytelling.configure CoffeeShop::Order, log: true, file: "log/orders.jsonl", keep_for: 7
Storytelling.configure TinyAgent, logger: Rails.logger
```

| Option | What it does |
|---|---|
| `log: true`, `logger:` | Writes each story to a logger (`$stdout` by default): `info`, or `warn` when it did not end `ok`. |
| `file:`, `keep_for:` | Saves one JSON line per story, and drops lines older than `keep_for` days. |
| `recorders:` | Any objects with `record(subject)`. |

A recorder that raises only warns: telling never breaks the work told.
`Storytelling::Recorders::JsonLines.new(path).records` reads them back.

## One file

With no YAML beside the script, the words come from after `__END__` in the
same file. That's how [`examples/coffee_shop.rb`](examples/coffee_shop.rb)
holds the app, its script and its words, and runs with plain `ruby`.

## Rails

```sh
bin/rails generate storytelling:story Shop::Checkout call pay:status ship
```

writes `config/initializers/stories/shop/checkout.rb` (inside
`to_prepare`, so it survives reloading) and `checkout.en.yml` beside it:
`call` is the story, `pay` is told by its value's `status`, `ship` by one
line. The YAML has a key for each, ready to edit.

## When something is off

```ruby
Storytelling.explain(CoffeeShop::Order)
```

prints what the script keeps, each step with the YAML path of its lines,
the ending, the totals, the narration, and which texts file it read.

When the script loads, it also warns about:

- a YAML key the script does not say (a typo, or a step that was removed);
- `header:`, `footer:` or `ending` in the YAML without its line in the script;
- `%{calls.X}`, `%{chronicle.X}` or `%{total.X}` naming something that does not exist.

## Just watch

No script at all, to explore:

```ruby
puts Storytelling.watch { Checkout.for(order).call }
```

```
Watched: ok in 1.2 s, 5 steps.
Most of the time (98%) went to Checkout#call.

1. Checkout.for(#<Order 42>) took 0 ms: #<Checkout ...>
2. Checkout#initialize(#<Order 42>) took 0 ms: #<Order 42>
3. Checkout#call() took 1.2 s: :sent
4. Checkout#pay(1250) took 800 ms: #<Receipt 7>
5. Checkout#ship("Post") took 400 ms: :sent
```

A `TracePoint` hears every method of your own code (under `root:`, outside
gems) down to `depth: 2`. It slows every call while it runs: use it to look
around, and a script for what runs in production.

## Under the script

The script is built from pieces you can also use alone:

| Piece | What it is |
|---|---|
| `Storytelling::Narrated` | Wraps methods with `Module#prepend` (visible in `ancestors`). The running story lives in fiber storage, so a step finds it without being handed it. |
| `Storytelling::Chronicle` | The record: `started_at`, `finished_at`, `status`, `error`, `steps`, `value` and its fields; `to_h` and `from_h` for JSON, through `Storytelling::Plain`. |
| `Storytelling::Story` | A story class with `header { }` and `step(StepClass) { }` blocks, for telling by hand. |
| `Storytelling::Format` | `quote`, `cut`, `seconds`, `number`, `plural`, `list`, `article`, `ordinal`, `ago`. |
| `Storytelling.listen { }`, `publish(subject)` | Hear what is published inside a block. |
| `Storytelling::Recorders` | `Memory`, `Log`, `JsonLines`, and `build(log:, file:, keep_for:, ...)`. |

## Design decisions

- **A script beside the code.** The classes stay plain; all the telling
  is in one place you can read top to bottom.
- **The YAML looks like the script.** Every key is a word in the script,
  so you can always find where a line comes from.
- **Raw values, words later.** The record keeps values; the words apply
  when it is read, so changing a sentence never touches saved data.
- **Warn early.** Missing methods raise at load; YAML keys and `%{}`
  parts the script cannot fill are warned about at load.
- **Telling never breaks the work.** Errors go on as they were; a failing
  recorder only warns.

## How it was built

The idea and the direction are mine: which words the script has, what a
story looks like, the coffee shop example. Most of the code and the tests
were written by Claude Code, an AI coding agent, in a few hours of
back-and-forth on 4 December 2026, while I was building tiny_agent. The
commit history shows that pace.

What that means for you:

- **It is tested, not proven.** The tests pass and the example runs, but
  no application uses it in production yet.
- **It is not on RubyGems yet.** Use it from GitHub (`gem "storytelling",
  github: "offjeff91/storytelling"`) or from a clone.
- **The version restarted at 0.1.0.** The history counts up to 0.32.0
  because every step of that day bumped the version; nothing was ever
  released under those numbers.
- **The script's words may still change** before a first release.

## Running the tests

```sh
bundle install
bundle exec rake test     # the tests
bundle exec standardrb .  # style
```

Ruby 3.2 or newer, for fiber storage.

## Contributing

Issues, examples, recorders and fixes are welcome. See
[CONTRIBUTING.md](CONTRIBUTING.md) for how to set up, make a change and
open a pull request.

## License

MIT. See [LICENSE](LICENSE).
