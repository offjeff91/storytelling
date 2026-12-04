# storytelling

Tell what your code did, step by step, in plain English. Listen to it from
outside a block, and keep it in memory, a log or a file.

With no setup at all, `Storytelling.watch { ... }` tells every call your
code made inside the block. For code that runs every day, write a script
beside it: which method is the story, which are its steps, and what each
value reads like. The classes themselves keep no line of storytelling. It was written for
[tiny_agent](../tiny-agent), which uses it to tell each question an LLM
agent answered, and it is written to be read like it: about 1,200 lines, no
dependencies.

**Contents:**
[Just watch](#just-watch) ·
[A script](#a-script) ·
[Declare it](#declare-it) ·
[A story](#a-story) ·
[Narrate the work](#narrate-the-work) ·
[A chronicle](#a-chronicle) ·
[Listen to a block](#listen-to-a-block) ·
[Recorders](#recorders) ·
[API reference](#api-reference) ·
[Design decisions](#design-decisions) ·
[Running the tests](#running-the-tests)

## Just watch

```ruby
gem "storytelling"
```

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

Nothing to declare: a `TracePoint` hears each Ruby method that starts
and returns while the block runs, and keeps those defined in files under
`root:` (the current directory) and outside any gem, in the order they
began. `depth: 2` keeps two levels of your own calls; raise it to see
further in. The result is a [`Narration`](#listen-to-a-block): `to_s`,
`value` (what the block returned), and `subjects.first`, a
`Storytelling::Watch::Watched` chronicle of `Call` steps. An error in the
block is raised again.

It only hears the thread that called it, and it slows every method call
while it runs: use it to explore, and `Narrated` below for what runs in
production.

## A script

```ruby
# lib/checkout_story.rb: Checkout itself knows nothing of this.
Storytelling.tell Checkout do
  story :call, with: -> { {} }            # as: a Chronicle, reader: :chronicle

  step(:pay) { |receipt, took| "Paid #{receipt.amount} (#{took})." }
  step(:ship) { |label, took, carrier| "Shipped with #{carrier} (#{took})." }

  outcome by: :status,
    ok: "Delivered.",
    timeout: ->(result) { "The post took #{plural(result.days, "day")}." },
    error: ->(message) { "Failed: #{message}" }

  total "pay.amount"
end

checkout.call
puts checkout.chronicle.story
checkout.chronicle.amount  # => 1250, the sum of every pay's amount
```

```
Told: Delivered.

1. Paid 1250 (800 ms).
2. Shipped with Post (400 ms).
```

| In the script | What it says |
|---|---|
| `story_for name, keep:, header:, footer:, as:, with:, reader:, clock:, say: do ... end` (or `tell_story_of`, `story`) | The method that opens and closes a chronicle each time it runs; while it runs, it is the current story, where every step called is written. The block only groups what is told of it (`header`, `tell`):  a step goes to whatever story is running, declared in the block or not. Without `as:`, its chronicle is a new class, `Checkout::Told`, or the `record`. Each option has a default: `reader:` is the record's name in snake case (`record "Shop::Delivery"` gives `delivery`), else `chronicle`; `clock:` is the class's own `clock` method, if it has one; without `with:`, a field whose default is a lambda is read by it inside the object (`fields question: -> { @messages.last[:text] }`). |
| `step(name) { \|value, took, *args\| }` | What a call reads like: its value, its duration as text (`"800 ms"`), its arguments. A step without a block reads like the default story. |
| `total "step.path"`, or `tell { total_of step: :path }` | Adds up what each call of the step answers to the path, and names the total by its last part: `total "pay.amount"` gives `chronicle.amount`. `Data` values add member by member. The long form is `total :name, from: :step, by: ->(value) { ... }`. |
| `tell :member, from: :method` (or `say`) | Tells by a member of the method's value, with lines from the texts file. `say :stop, from: :send_message` makes each call of send_message a step, told by `steps.send_message.<stop>`; The story's end is told the same way by `story_for :call, say: :status`, with `outcome.<status>`; without `say:`, by the value's `status`, when it has one. The same as `step name, by:` and `outcome by:`. |
| `outcome by:, **sayings` | The end of the story, by status: `by:` reads the status from the value (a method name or a lambda); each saying is a text, or a lambda given the value (the error message for `:error`). `:running` is the text while it runs. |
| `ending by: :status` (or `outcome by:`) | With texts in a file named like the script, `checkout_story.en.yml` next to `checkout_story.rb`, a status with no saying reads `outcome.<status>` there. Its `%{...}` parts are filled with no code: the members of the story's value (`%{status}`, `%{text}`...), the chronicle's fields, `%{error}` and `%{took}`; strings cut to 200 characters. `with: -> { {} }` adds values; `texts "other.yml"` names another file. |
| `step :pack, by: :kind` | With no block, the line comes from the texts file: `steps.pack.<kind>`, or `steps.pack.other`; without `by:`, `steps.pack` itself. Its `%{...}` parts are the value's members, `%{took}` and `%{args}`. A dotted part reads further in, through arrays: `%{boxes.label}` is every box's label, joined by commas; a hash reads as JSON. |
| The texts file, laid out like the script | The story's method (`call:`), and inside it: `header:` and `footer:` (the lines above and below the steps; said by `header: true` and `footer: true` on `story_for`, or a `header`/`footer` line), `ending by status:` (said by `ending by: :status`; `ok:`, `error:`...), and each step's method (`send_message:` → `by stop:` → `done:`...; said by `step :send_message, by: :stop`). Then `narration:` with `last line:` and `when none:`. Four kinds of key: a method's name, `by <field>`, a value, and the gem's words (`header`, `ending`, `last line`, `when none`). Older layouts still read. A key the script does not say is warned about at load. |
| `header:` in the texts file | A list of header lines, used when the script declares no `header` block. They can use what outcome texts can, plus `%{outcome}`, `%{calls.pack}` (how many calls of a step) and `%{chronicle.grams}` (any method of the chronicle). Integers read with commas. A part in `[brackets]` is left out when a value in it is nil, zero or empty: `"Took %{took}[, cost $%{chronicle.cost}]."` |
| `narration:` in the texts file | `summary:` closes `owner.narrate { }` (`%{count}`, `%{took}`, `%{total.<name>}`, the sum of a value over the stories); `nothing:` is the text when none was told. |
| `total name, from:, by:, start: 0` | A sum over the calls of one step, with `+`: `chronicle.total(name)`, and a reader, `chronicle.paid`, unless the chronicle has one. |
| `header { }` | A header line; without any, `Told: <outcome>`. (`header :question` declares a field, like `keep` but required.) |
| `keep :question, :size` | Values the story keeps: copied from the object (its method of that name, else its `@variable`) when each story starts, so a story saved and read back still tells them without the object. Each is optional, nil when the object lacks it. Then `%{question}` in the texts file, and `object.story.told.question`. |
| `fields name, other: default` | The fields of the chronicle without naming its class: the script makes it, hidden. When the story starts, each field is read inside the object: by its lambda default, else by the object's method of that name, else by its `@name` instance variable (`fields :question` reads `@question`). Then `checkout.story` is the told text (a `String`), with the chronicle behind it in `checkout.story.told`. |
| `record "Shop::Delivery" do ... end` | Makes the chronicle class and names it; the block is its body: `fields`, and methods such as `def paid = total(:paid)`. |
| `narration on: Shop do ... end` | Without this line, a `narration:` section in the texts file is enough: `narrate` goes on the top-level namespace of the class told (`Shop` for `Shop::Checkout`). Defines `Shop.narrate { }`, a `Narration` of this script's chronicles (`stories`, each one's text; `subjects`, the chronicles); the block is its body, such as a private `summary`. |
| `record_to { [recorders] }` | Hands each chronicle to these recorders when its story ends, also after an error. Asked again each time. Without it, the recorders set by `Storytelling.configure`. |
| `helpers { def ... }` | Methods for the blocks. |

Where the chronicles go is set apart from the script, at boot:

```ruby
Storytelling.configure Shop::Delivery, log: true, file: "log/deliveries.jsonl", keep_for: 7, fee: 2.5
Shop::Delivery.settings[:fee]  # => 2.5, any other key is a setting the script can read; delivery.settings too
```

`log:`, `logger:`, `tag:` (by default the first name in snake case,
`shop`), `file:`, `keep_for:` and `recorders:` become the script's
recorders, as with `Recorders.build`; saved chronicles read back through
the class's `from_h`. Configuring again replaces it all;
`Storytelling.configure(Shop::Delivery)` with no keys sets nothing.

The blocks run when someone reads the story, with the `Format` helpers,
`chronicle`, `step` (the call being told), `calls(name)`, `total(name)`
and `outcome`. Until then the chronicle keeps raw values: each call is a
`Storytelling::Call` with its arguments, value and duration, and the
story's value is `chronicle.value`. `to_h` saves them through `Plain`, so
a chronicle read back from a file tells the same story.

`tell` checks the methods when the script loads: a misspelled or renamed
method raises `ArgumentError` there, not later in silence. It wraps them
with `Narrated`, from outside, and each keeps its visibility.

## A whole app in one file

```sh
ruby examples/coffee_shop.rb
```

A coffee shop: each order pays, then makes each drink; a declined card,
a drink with no milk left and a drink not on the menu each end their own
way. The `Order` class knows nothing of storytelling; the script tells it
from outside, and its words are YAML after `__END__`, at the bottom of the
same file: with no texts file next to a script, storytelling reads them
there. `CoffeeShop.narrate { }` tells every order, then the total charged.

## Starting a story in Rails

```sh
bin/rails generate storytelling:story Shop::Checkout call pay:status ship
```

writes `config/initializers/stories/shop/checkout.rb` and
`checkout.en.yml` next to it: the script tells `Shop::Checkout#call`, `pay`
told by its value's `status`, `ship` by one line; the texts file has a
section for each, laid out like the script, ready to edit.
`Storytelling.explain(Shop::Checkout)` prints what the script reads and
where its words are; names in the texts file that the script lacks are
warned about at load.

## Declare it

The same, written inside the class:


```ruby
class Checkout
  extend Storytelling::Narrated

  narrates :call, with: -> { {number: @order.number} }  # as: Chronicle
  step :pay
  step :ship

  def initialize(order) = @order = order

  def call
    pay(@order.total)
    ship("Post")
  end

  private

  def pay(amount) = gateway.charge(amount)
  def ship(carrier) = post.send(@order, carrier)
end

checkout = Checkout.new(order)
checkout.call
puts checkout.chronicle.story
```

```
Chronicle: ok in 1.2 s, 2 steps.

1. pay(1250) took 800 ms: #<Receipt ...>
2. ship("Post") took 400 ms: :sent
```

What code shows, storytelling takes: when the story started and ended, how
it ended (its value, or the error, which goes on), and each step's
arguments, value and duration, in order. A step called outside a story
just runs. The default story also says where the time went when one step
took at least half of it ("Most of the time (75%) went to pay."), and
tells calls of the same method in a row in one line ("ship called 3
times, with "Post", "Air" and "Sea", 300 ms in all."). What code cannot show, the class gives:

| Option | What it gives |
|---|---|
| `narrates name, as:` | The chronicle class (a [`Chronicle`](#a-chronicle) subclass). |
| `with: -> { {} }` | Its fields, read inside the object. |
| `reader: :chronicle` | The reader that holds the last chronicle; in a script with a `record`, its name in snake case. |
| `clock: :clock` | A method returning a clock, for tests. |
| `step name, as:` | A step class with `from_call(args:, value:, duration:)`; without it, a `Storytelling::Call`. |

The wrappers live in one prepended module, `Checkout::Narrated`, which
`Checkout.ancestors` shows; each calls the class's own method with
`super`. The chronicle being filled is kept in fiber storage, so a step
finds it without being handed it. Step methods become private; the story
method keeps its visibility. Below, the pieces it is made of, each usable
alone.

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
| `list(items, last: "and")` | `rent, groceries and pets` |
| `article(word)` | `a step`, `an error`, `an hour`, `a user` |
| `ordinal(number)` | `1st`, `12th`, `22nd` |
| `ago(time, now: Time.now)` | `just now`, `3 minutes ago`, `yesterday` |

They are also module methods: `Storytelling::Format.seconds(0.5)`.

A header block that returns `nil` adds no line, so a header can speak
only when it has something to say. To tell several steps in one line,
override the private `step_texts`, which returns one text per numbered
line.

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

Inside the work, `timed` measures one step with the same kind of clock:

```ruby
receipt, duration = timed(clock:) { gateway.charge(@order) }
@order.steps << Paid.new(amount: receipt.amount, duration:)
```

## A chronicle

`Storytelling::Chronicle` is the record `narrates` keeps: when it started
and ended, how it ended, and its steps. A subclass declares its own fields:

```ruby
class Delivery < Storytelling::Chronicle
  fields :address, boxes: 1   # required, and optional with a default

  private

  def status_of(value) = (value == :delivered) ? :ok : :late
end

delivery = Delivery.new(address: "Main St", started_at: Time.now)
delivery.boxes            # => 1
delivery.steps << Packed.new(boxes: 2)
Delivery.from_h(JSON.parse(JSON.generate(delivery.to_h), symbolize_names: true))
```

| It gives | What it does |
|---|---|
| `fields :a, b: default` | Keywords for `new` (a missing or unknown one raises `ArgumentError`), readers, and a place in `to_h`. |
| `started_at`, `finished_at`, `status`, `error`, `steps`, `value` | The record; `value` is what the story returned. `steps` is an array to add to. |
| `finished(value, at:)`, `failed(error, at:)` | What `narrate` calls. The status comes from `status_of(value)`, `:ok` unless the subclass says otherwise; a failure is `:error`, with `"IOError: disk full"` in `error`. |
| `finish(status, at:, error: nil)` | Ends it by hand. |
| `ok?`, `duration` | `status == :ok`; seconds from start to end, or `nil` while it runs. |
| `to_h`, `Chronicle.from_h(hash)` | A plain hash for JSON, and back, with no code of yours: fields and steps go through `Storytelling::Plain`. |

`Plain.dump` saves a `Data` object as its own `to_h` plus
`type: "Its::ClassName"`, a symbol as `":name"`, and arrays and hashes
item by item; `Plain.load` builds them back. It builds only `Data`
classes, never another constant named in a file. A string that looks
like `":name"` comes back as a symbol, and times inside steps stay
strings.

## Listen to a block

```ruby
heard = Storytelling.listen do
  Checkout.new(order).call
end

heard # => [order], everything published while the block ran
```

`narrate` keeps it as a `Storytelling::Narration`, with the stories and
the block's value:

```ruby
narration = Storytelling.narrate(only: Order) { Checkout.new(order).call }

puts narration    # each order's story, a blank line between them
narration.value   # => :shipped, what the block returned
narration.subjects
```

`only:` keeps the subjects of one class. With more than one story, it
closes with `In total: 3 stories, 2.1 s.`; `narration.duration` adds up
the times, and `narration.total(:cost)` adds up any value with `+`,
skipping `nil`. A subclass of `Narration` can write its own closing
paragraph with a private `summary`, and its own text for when nothing was
told with `nothing_told`; `OrdersNarration.narrate { }`
returns one of its own.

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

For the usual settings, `Recorders.build` makes them from options that fit
in a YAML file:

```ruby
Storytelling::Recorders.build(log: true, tag: "shop", file: "log/orders.jsonl", keep_for: 7, load: Order.method(:from_h))
# => [a Log to $stdout, a JsonLines]; logger: picks another logger
```

`keep_for` without `file` raises `ArgumentError`.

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
| `Storytelling::Story` | Class: `header { }`, `step(StepClass) { \|step\| }`, `headers`, `step_lines`. Instance: `new(subject)`, `to_s`, and private `subject` and `step_texts`. |
| `Storytelling::Format` | `MAX_TEXT` (200), `quote`, `cut`, `seconds`, `number`, `plural`, `list`, `article`, `ordinal`, `ago`. |
| `Storytelling.watch(root: Dir.pwd, depth: 2) { }` | A `Narration` of one `Watch::Watched` chronicle of the block's calls. |
| `Storytelling.tell(Class) { }` | See [A script](#a-script); returns the `Script`. |
| `Storytelling.configure(ChronicleClass, log:, logger:, tag:, file:, keep_for:, recorders:, **settings)` | Where a script's chronicles are recorded, and its settings: `ChronicleClass.settings`. Instead of the chronicle class, the class told or the `narration on:` owner (`Storytelling.configure(TinyAgent, ...)`). |
| `Storytelling::Narrated` | `narrates(name, as:, with:, reader:, clock:)`, `step(name, as:)`; `Narrated::CURRENT` (the fiber storage key). |
| `Storytelling::Call` | `name`, `args`, `value`, `duration`, the default step. |
| `Storytelling::Narrator` | Private `narrate(subject, clock: -> { Time.now }) { }` and `timed(clock: -> { Time.now }) { }`; `Narrator::Unfinished`. |
| `Storytelling::Chronicle` | See [A chronicle](#a-chronicle). |
| `Storytelling` | `listen { }` (returns what was published), `narrate(only: nil) { }` (a `Narration`), `publish(subject)`, `LISTENERS` (the fiber storage key). |
| `Storytelling::Plain` | `dump(value)`, `load(value)`: values to JSON-ready ones and back. |
| `Storytelling::Narration` | `Narration.narrate(only: nil) { }`, `new(subjects, value: nil)`, `subjects`, `value`, `duration`, `total(name)`, `to_s`; private `summary` and `nothing_told` to override. |
| `Storytelling::Recorders` | `record(subject, to: recorders)`, `build(log:, logger:, tag:, file:, keep_for:, load:)`, and `Memory`, `Log`, `JsonLines` above. |

## Design decisions

- **A script beside the code.** `tell` keeps every line of telling out
  of the classes it tells. It keeps raw values and tells them only when
  read, so the words can change without touching saved records.
- **Watch to explore, declare to keep.** `watch` needs nothing but
  costs time on every call and records everything; `Narrated` costs only
  on the declared methods. One gem, two prices, the same stories.
- **Infer, then ask.** `Narrated` wraps methods with `Module#prepend`,
  not `TracePoint`: only the declared methods, visible in `ancestors`,
  with nothing to switch on or off. The class adds only what code cannot
  know, such as which fields matter or what a step means.
- **Declarations on the class.** `header` and `step` keep blocks on the
  story class, and `to_s` runs them with `instance_exec`, as Rails does with
  `before_action`. A new kind of step is a new `step` line, not a change to
  `to_s`.
- **No dispatch by method name.** Steps are found by their class in a
  hash, never by building a method name from it: nothing to break when a
  class is renamed, and every line can be found with a search.
- **The work does not tell itself.** `narrate` holds the start, the end,
  the error and the publishing, and `timed` the clock arithmetic; the
  block holds only the work.
- **Declare fields, not code.** `Chronicle` knows what every record of
  steps has; a subclass names its fields in one line, and `Plain` saves
  them and the steps by their classes, so no app writes `to_h` or
  `from_h`.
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
