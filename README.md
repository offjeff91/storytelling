# storytelling

Tell what your code did, step by step, in plain English. Listen to it from
outside a block, and keep it in memory, a log or a file.

It knows nothing about the code it tells: you give it a subject with steps
and say what each step reads like. It was written for
[tiny_agent](../tiny-agent), which uses it to tell each question an LLM
agent answered, and it is written to be read like it: about 330 lines, no
dependencies.

**Contents:**
[A story](#a-story) ·
[Narrate the work](#narrate-the-work) ·
[Listen to a block](#listen-to-a-block) ·
[Recorders](#recorders) ·
[API reference](#api-reference) ·
[Design decisions](#design-decisions) ·
[Running the tests](#running-the-tests)

## A story

A subject is anything with `steps`. A story declares a line for the header
and one per kind of step:

```ruby
require "storytelling"

Paid = Data.define(:amount)
Shipped = Data.define(:carrier, :days)
Order = Struct.new(:number, :steps, :status)

class OrderStory < Storytelling::Story
  header { "Order #{subject.number}" }
  header { "#{plural(subject.steps.size, "step")}." }

  step(Paid) { |paid| "Paid $#{number(paid.amount)}." }
  step(Shipped) { |shipped| "Shipped with #{quote(shipped.carrier)}, #{arrival(shipped)}." }

  private

  def arrival(shipped) = "arriving in #{plural(shipped.days, "day")}"
end

order = Order.new(42, [Paid.new(amount: 1_250), Shipped.new(carrier: "Post", days: 1)])
puts OrderStory.new(order)
```

```
Order 42
2 steps.

1. Paid $1,250.
2. Shipped with "Post", arriving in 1 day.
```

Each block runs inside the story (`instance_exec`), so it can call
`subject`, the story's private methods, and the `Format` helpers:

| Helper | Example |
|---|---|
| `quote(text)` | `"Hello"`, cut to 200 characters |
| `cut(text, max = 200)` | `aaa...` |
| `seconds(value)` | `301 ms`, `2.5 s` |
| `number(value)` | `1,234,567` |
| `plural(count, word)` | `1 step`, `2 steps` |

They are also module methods: `Storytelling::Format.seconds(0.5)`.

A step the story has no line for raises `ArgumentError`
(`OrderStory does not know how to tell a Refunded`). The declarations
belong to the class that makes them: a subclass of `OrderStory` starts
with none.

## Narrate the work

`Storytelling::Narrator` wraps the work a story is about, so the work
itself has no telling in it:

```ruby
class Checkout
  include Storytelling::Narrator

  def initialize(order) = @order = order

  def call
    narrate(@order) do
      pay
      ship
      :shipped
    end
  end
end
```

The subject answers two methods, which the order can add:

```ruby
Order = Struct.new(:number, :steps, :status) do
  def finished(value, at:) = self.status = value
  def failed(error, at:) = self.status = :failed
end
```

When the block returns, `narrate` calls `@order.finished(value, at:)`;
when it raises, `@order.failed(error, at:)`, and the error goes on. Either
way, it then publishes `@order` for whoever listens. The subject decides
what to keep: a status, a time, an error message.

The block must end with its value. A `return` or `break` inside it would
leave before the subject hears how it ended, so `narrate` raises
`Storytelling::Narrator::Unfinished` instead of letting that pass. Pass
`clock:`, anything with `call` returning a `Time`, to control the times in
tests.

## Listen to a block

```ruby
heard = Storytelling.listen do
  Checkout.new(order).call
end

heard # => [order], everything published while the block ran
```

The code inside the block does not know it is heard. `publish(subject)`
hands the subject to every block listening at that moment, and does
nothing when none is. The listeners live in fiber storage: each request
or thread hears only its own work, a thread or fiber started inside the
block is heard too, and blocks may nest, each hearing what happens inside
it.

## Recorders

A recorder is any object with `record(subject)`. Three come with the gem:

| Recorder | Needs of the subject | What it does |
|---|---|---|
| `Recorders::Memory.new(limit: 100)` | nothing | Keeps the last `limit` subjects: `records`, `last`. |
| `Recorders::Log.new(logger, tag: nil)` | `story`, and `ok?` if it has one | Writes the story as one log entry, starting with `[tag]`: `info`, or `warn` when `ok?` is false. |
| `Recorders::JsonLines.new(path, keep_for: nil, load: nil)` | `to_h` | Saves one JSON line per subject; `records` reads them back, each through `load`. |

```ruby
class Order
  def story = OrderStory.new(self).to_s
  def ok? = status != :failed
end

recorders = [
  Storytelling::Recorders::Log.new(Logger.new($stdout), tag: "shop"),
  Storytelling::Recorders::JsonLines.new("log/orders.jsonl", keep_for: 7)
]

Storytelling::Recorders.record(order, to: recorders)
recorders.last.records # => [{number: 42, steps: [...], status: "shipped"}], read back as JSON
```

Pass `load:`, such as `Order.method(:from_h)`, to read records back as
objects instead of hashes.

`Recorders.record` hands the subject to each recorder. One that raises
only warns (`storytelling: Log could not record a Order: ...`), and the
others still record: watching must never break the work watched.

Each JSON line reads `{"recorded_at": "...", "record": {...subject.to_h}}`.
With `keep_for: 7`, each save deletes the lines recorded more than 7 days
ago; without it, the file only grows. Each save rewrites the file through
a temporary one, so a reader never sees half a file, and a lock keeps the
threads of one process from saving at once. Several processes writing the
same file are not coordinated: for that, write a recorder for a database.

## API reference

| Name | Methods |
|---|---|
| `Storytelling::Story` | Class: `header { }`, `step(StepClass) { \|step\| }`, `headers`, `step_lines`. Instance: `new(subject)`, `to_s`, and private `subject`. |
| `Storytelling::Format` | `MAX_TEXT` (200), `quote`, `cut`, `seconds`, `number`, `plural`. |
| `Storytelling::Narrator` | Private `narrate(subject, clock: -> { Time.now }) { }`; `Narrator::Unfinished`. |
| `Storytelling` | `listen { }` (returns what was published), `publish(subject)`, `LISTENERS` (the fiber storage key). |
| `Storytelling::Recorders` | `record(subject, to: recorders)`, and `Memory`, `Log`, `JsonLines` above. |

## Design decisions

- **Declarations on the class.** `header` and `step` keep blocks on the
  story class, and `to_s` runs them with `instance_exec`, as Rails does with
  `before_action`. A new kind of step is a new `step` line, not a change to
  `to_s`.
- **No dispatch by method name.** Steps are found by their class in a
  hash, never by building a method name from it: nothing to break when a
  class is renamed, and every line can be found with a search.
- **The work does not tell itself.** `narrate` holds the start, the end,
  the error and the publishing; the block holds only the work.
- **Publish and listen through fiber storage.** Like
  `ActiveSupport::Notifications`, but scoped to a block and to the current
  fiber, so concurrent requests never hear each other.
- **Recorders ask little.** `story`, `ok?` and `to_h` are all a subject
  needs, so the same three recorders keep orders, jobs or an agent's
  questions.

## Running the tests

```
bundle install
bundle exec rake test     # the tests
bundle exec standardrb .  # style
```

Ruby 3.2 or newer, for fiber storage.
