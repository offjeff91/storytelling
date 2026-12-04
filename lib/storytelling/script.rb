require "yaml"

module Storytelling
  # Tells a class's work from outside it: the class keeps no line of
  # storytelling, and one script says which method is the story, which
  # are its steps, and what each value reads like.
  #
  #   Storytelling.tell Checkout do
  #     story :call, with: -> { {number: @order.number} }
  #
  #     step(:pay) { |receipt, took| "Paid #{receipt.amount} (#{took})." }
  #     step(:ship) { |label, took, carrier| "Shipped with #{carrier} (#{took})." }
  #
  #     outcome by: :status,
  #       ok: "Delivered.",
  #       timeout: ->(result) { "The post took too long: #{result.wait} days." },
  #       error: ->(message) { "Failed: #{message}" }
  #
  #     total :paid, from: :pay, by: ->(receipt) { receipt.amount }
  #   end
  #
  # tell wraps the methods (Narrated, prepended from outside) and checks
  # they exist, so a renamed method fails when the script loads. The steps
  # keep their raw values, arguments and durations; the lines are told only
  # when someone reads the story, so a chronicle read back from a file
  # tells the same story.
  class Script
    # Each chronicle class told, with its script.
    def self.registry = @registry ||= {}

    def self.for(chronicle_class)
      chronicle_class.ancestors.lazy.filter_map { |ancestor| registry[ancestor] }.first
    end

    attr_reader :steps, :headers, :outcomes

    def initialize(target)
      @target = target
      @steps = {}
      @step_by = {}
      @headers = []
      @outcomes = {}
      @totals = {}
      @sayings = []
      @helpers = Module.new
    end

    # The method that is the whole story. as: is the chronicle class; by
    # default, a new one named Told inside the target. with: gives its
    # fields, read inside the object.
    # Without reader:, the chronicle is read by the record's name in snake
    # case (record "Shop::Delivery" gives delivery), or chronicle. Without
    # clock:, a clock method of the class is the clock, if it has one.
    # Without with:, the fields whose default is a lambda are read by it,
    # inside the object: fields question: -> { @messages.last[:text] }.
    # say: tells the story's end by a member of its value, with the line at
    # outcome.<that member> in the texts file: story :call, say: :status.
    #
    # The block groups the steps usually called while the story runs:
    #   tell_story_of :call, say: :status do
    #     say :stop, from: :send_message
    #   end
    # It is only grouping: a step is written in whatever story is running
    # when it is called, declared inside a block or not.
    #
    # keep:, header: and footer: say the same as the keep, header and
    # footer lines inside the block:
    #   story_for :call, keep: [:question], header: true, footer: true do
    def tell_story_of(name, as: nil, reader: nil, with: nil, clock: nil, say: nil, keep: nil, header: false, footer: false, &steps)
      @by = say if say
      @story = {name:, as:, reader:, with:, clock:}
      keep(*keep) if keep
      self.header if header
      self.footer if footer
      instance_eval(&steps) if steps
    end
    alias_method :story, :tell_story_of
    alias_method :story_for, :tell_story_of

    # ending by: :status, how the story ended, by that member of its value:
    # the line at call.ending by status.<value> in the texts file.
    def ending(by:) = outcome(by:)

    # Inside the story: tell :stop, from: :send_message is say; a block
    # holds what the story adds up, such as total_of.
    def tell(member = nil, from: nil, &block)
      return instance_eval(&block) if block
      say(member, from:)
    end

    # total_of send_message: :usage, the same as total "send_message.usage".
    def total_of(**paths)
      paths.each { |step, path| total("#{step}.#{path}") }
    end

    # How a call of a step method reads: the block gets its value, its
    # duration as text, and its arguments.
    #
    # Without a block, the line comes from the texts file: steps.<name>,
    # or with by: (a member of the value, such as :stop) steps.<name>.<its
    # value>, falling back to steps.<name>.other. Its %{...} parts are the
    # value's members, %{took} and %{args}; a dotted part reads further in,
    # through arrays too: %{tool_calls.name} is every name, joined by commas.
    def step(name, by: nil, &line)
      @steps[name] = line
      @step_by[name] = by
    end

    # say :stop, from: :send_message: each call of send_message is a step,
    # told by the line at steps.send_message.<its value's stop>. From the
    # story's own method (say :status, from: :call), the story's end is told
    # by outcome.<status>. The same as step name, by: and outcome by:.
    def say(member, from:)
      @sayings << [member, from]
    end

    # The text for a call of a step with no block, or nil.
    def step_text(call)
      by = @step_by[call.name]
      return text(:steps, call.name) unless by
      texts = text(:steps, call.name)
      texts && (texts[call.value.public_send(by).to_s] || texts["other"])
    end

    # A header line; without any, "Told: ok in 1.2 s, 3 steps."
    # The story's last lines, after the steps: call.footer in the texts file,
    # filled like the header.
    def footer
      @footer_said = true
    end

    # Values the story keeps, copied from the object when each story starts
    # (by its method of that name, else its @variable), so it still tells
    # them once saved and read back without the object. Each is optional:
    # one the object lacks is nil.
    #   keep :question, :history_size
    def keep(*names)
      fields(**names.to_h { |name| [name, nil] })
    end

    # With a block, a header line. With names, the fields the header tells,
    # read from the object when the story starts (see fields):
    #   header :question, history_size: 0
    # Alone, it says the header's lines are in the texts file (call.header).
    def header(*required, **optional, &line)
      @header_said = true
      @headers << line if line
      fields(*required, **optional) if required.any? || optional.any?
    end

    # How the story ended, by status: a text, or a lambda given the value
    # (the error message for :error). by: reads the status from the value,
    # a method name or a lambda; :running is the text while it runs.
    # A status with no saying here is looked up in the texts file, under
    # outcome:, and its %{name} parts filled with values (see Telling#values),
    # plus what with: returns, if given.
    def outcome(by: nil, with: nil, **sayings)
      @outcome_said = true
      @by = by
      @outcome_values = with
      @outcomes = sayings
    end

    # A YAML file of texts, like a Rails locale, relative to the script's
    # file. Without a call, tell reads the file named like the script's,
    # with .en.yml for .rb, when there is one:
    #
    #   outcome:
    #     ok: "Answer: %{answer}"
    #     refused: "The model refused to answer."
    def texts(path)
      base = File.dirname(caller_locations(1, 1).first.path)
      read_texts(File.expand_path(path, base))
    end

    def read_texts(file)
      @texts_file = file
      @texts = YAML.load_file(file)
    end

    # Texts given as YAML text; where names it for explain.
    def read_texts_from(yaml, where)
      @texts_file = where
      @texts = YAML.safe_load(yaml)
    end

    # The text at keys in the texts file, or nil.
    def text(*keys) = @texts&.dig(*keys.map(&:to_s))

    attr_reader :outcome_values

    # A sum over the calls of one step: by: reads each value, start: is
    # where the sum begins (0 by default; anything with +). The chronicle
    # gets a reader of that name, unless it has one: trace.tokens.
    # total "send_message.usage" sums what each send_message call's value
    # answers to usage; Data values add member by member. The total is named
    # by the last part (usage). The long form: total :name, from:, by:.
    def total(name, from: nil, by: nil, start: 0)
      if from
        @totals[name] = {from:, by:, start:}
      else
        step, *path = name.to_s.split(".")
        @totals[path.last.to_sym] = {from: step.to_sym, path:}
      end
    end

    # The fields of the chronicle the script makes, without naming it: the
    # same as fields inside record. A lambda default is read inside the
    # object when the story starts.
    def fields(*required, **optional)
      @fields = [required, optional]
    end

    # Whether owner names this script: its class, or where its narration is.
    def tells?(owner) = owner == @target || owner == @narration&.dig(:on)

    # The chronicle class, made here and named path ("Shop::Delivery"); the
    # block is its body: fields, and methods such as totals.
    def record(path, &body)
      @record = {path:, body:}
    end

    # A narrate method on owner (owner.narrate { }) returning a Narration
    # of this script's chronicles; the block is the Narration subclass's
    # body, such as its summary.
    def narration(on:, as: :narrate, &body)
      @narration = {on:, as:, body:}
    end

    # Where each chronicle goes once its story ends: the block returns the
    # recorders, asked again each time.
    def record_to(&recorders)
      @record_to = recorders
    end

    # Methods for the lines, defined in the block.
    def helpers(&block)
      return @helpers unless block
      @helpers.module_eval(&block)
    end

    def apply
      raise ArgumentError, "the script for #{@target} needs a story: story :method_name" unless @story
      @sayings.each { |member, from| (from == @story[:name]) ? @by = member : step(from, by: member) }
      @by_method = @texts&.key?(@story[:name].to_s)
      @texts = by_sections(@texts) if @by_method
      [@story[:name], *@steps.keys].each { |name| check(name) }

      chronicle = @story[:as] || made_record
      @target.extend(Narrated) unless @target.is_a?(Narrated)
      @chronicle = chronicle
      @totals.each_key do |name|
        # Through the script, not total(name): a kept field may be named total.
        chronicle.define_method(name) { script.total_for(self, name) } unless chronicle.method_defined?(name)
      end
      script = self
      @target.narrates(@story[:name], as: chronicle, record_to: @record_to || -> { script.recorders },
        reader: @story[:reader] || default_reader, clock: @story[:clock] || default_clock,
        with: @story[:with] || field_readers(chronicle))
      @steps.each_key { |name| @target.step(name) }
      reader = @story[:reader] || default_reader
      @target.send(:private, reader) unless @record || @story[:reader]
      @target.define_method(:story) { (told = send(reader)) && Told.new(told) } unless @target.method_defined?(:story)
      Script.registry[chronicle] = self
      # Without narration on:, a narration: section in the texts file puts
      # narrate on the target's top-level namespace (TinyAgent for
      # TinyAgent::Agent::Run).
      @narration ||= {on: Object.const_get(@target.name.split("::").first), as: :narrate, body: nil} if text(:narration) && @target.name
      make_narration(chronicle) if @narration
      text_problems(chronicle).each { |problem| warn "storytelling: #{problem}" }
    end

    # What the story reads and where its words are, in plain text:
    # Storytelling.explain(Shop::Checkout).
    def explain
      fields = @chronicle.declared_fields.map { |name, default| default.is_a?(Proc) ? "#{name} (by its lambda)" : "#{name} (from #{@target}##{name} or @#{name})" }
      at = ->(name, by) { (@by_method ? [@story[:name], name, by && "by #{by}", by && "<#{by}>"] : ["steps", name, by && "<#{by}>"]).compact.join(".") }
      steps = @steps.keys.map { |name| @step_by[name] ? "#{name}, told by its value's #{@step_by[name]}: #{at.call(name, @step_by[name])}" : "#{name}: #{at.call(name, nil)}" }
      by = @by.is_a?(Symbol) ? @by : "status"
      ends = @by_method ? "#{@story[:name]}.ending by #{by}.<#{by}>" : "outcome.<#{by}>"
      [
        "#{@target}##{@story[:name]} is told as a story, read with #{@target}#story.",
        "Kept with it: #{fields.empty? ? "nothing more" : fields.join(", ")}.",
        "Steps: #{steps.empty? ? "none" : steps.join("; ")}.",
        "Ends: #{ends} of what #{@story[:name]} returns; its error when it raises.",
        ("Totals: #{@totals.keys.join(", ")}." if @totals.any?),
        ("Narrated by #{@narration[:on]}.#{@narration[:as]} { }." if @narration),
        "Texts: #{@texts_file || "none, a default story"}."
      ].compact.join("\n")
    end

    # A texts file laid out like the script, by method:
    #   call:          header: [...], status: {ok: ...}
    #   send_message:  stop: {done: ...}
    #   narration:     summary: ...
    # read as the sections header:, outcome:, steps: and narration:.
    def by_sections(texts)
      name = @story[:name].to_s
      story = texts[name] || {}
      by = (@by.is_a?(Symbol) ? @by : :status).to_s
      steps = @steps.keys.to_h do |step|
        entry = story.key?(step.to_s) ? story[step.to_s] : texts[step.to_s]
        field = @step_by[step]&.to_s
        [step.to_s, (field && entry.is_a?(Hash)) ? (entry["by #{field}"] || entry[field]) : entry]
      end
      ending = story["ending by #{by}"] || story["outcome"] || story[by]
      @unknown_sections = (texts.keys - [name, "narration", *steps.keys]).map { |key| "#{key}:" } +
        (story.keys - ["header", "footer", "ending by #{by}", "outcome", by, *steps.keys]).map { |key| "#{name}.#{key}:" }
      @unsaid = []
      @unsaid << "#{name}.header: in the texts file but no header line in the script" if story["header"] && !@header_said
      @unsaid << "#{name}.footer: in the texts file but no footer line in the script" if story["footer"] && !@footer_said
      @unsaid << "#{name}.#{story.key?("outcome") ? "outcome" : "ending by #{by}"}: in the texts file but no ending line in the script" if (story["outcome"] || story["ending by #{by}"]) && !@outcome_said
      {"header" => story["header"], "footer" => story["footer"], "outcome" => ending, "steps" => steps.compact, "narration" => narration_texts(texts["narration"])}.compact
    end

    # narration: last line: and when none:, or the older summary: and nothing:.
    def narration_texts(texts)
      texts && {"summary" => texts["last line"] || texts["summary"], "nothing" => texts["when none"] || texts["nothing"]}.compact
    end

    # What the texts file names that this script does not have: a step under
    # steps:, %{calls.<step>}, %{chronicle.<method>}, %{total.<name>}. Told
    # at load, so a typo shows before a story is.
    def text_problems(chronicle)
      return [] unless @texts
      steps = @steps.keys.map(&:to_s)
      problems = (text(:steps) || {}).keys.reject { |name| steps.include?(name) }
        .map { |name| "steps.#{name} in the texts file: #{@target} has no step #{name}" }
      problems += Array(@unknown_sections).map { |key| "#{key} in the texts file: #{@target} tells nothing by that name" }
      problems += Array(@unsaid)
      lines = Array(text(:header)) + Array(text(:footer)) + [text(:narration, "summary")].compact
      lines.flat_map { |line| line.scan(/%\{([\w.]+)\}/).flatten }.uniq.each do |path|
        kind, name = path.split(".")
        next unless name
        problem =
          case kind
          when "calls" then "%{#{path}}: no step #{name}" unless steps.include?(name)
          when "chronicle" then "%{#{path}}: the story has no #{name}" unless chronicle.method_defined?(name)
          when "total" then "%{#{path}}: no total or field #{name}" unless chronicle.method_defined?(name)
          end
        problems << problem if problem
      end
      problems
    end

    # What Storytelling.configure set: the recorders built from log:,
    # logger:, tag:, file:, keep_for: and recorders: (see Recorders.build),
    # and every other key as a setting.
    def configure(log: false, logger: nil, tag: nil, file: nil, keep_for: nil, recorders: [], **settings)
      tag ||= default_tag
      @recorders = recorders + Recorders.build(log:, logger:, tag:, file:, keep_for:, load: @chronicle.method(:from_h))
      @settings = settings
    end

    def recorders = @recorders || []

    def settings = @settings || {}

    def text_of(chronicle) = Telling.new(self, chronicle).to_s

    def status_of(value)
      case @by
      when nil then value.respond_to?(:status) ? value.status : :ok
      when Symbol then value.public_send(@by)
      else @by.call(value)
      end
    end

    def total_for(chronicle, name)
      spec = @totals.fetch(name) { raise ArgumentError, "#{chronicle.class} has no total named #{name}" }
      calls = chronicle.steps.select { |step| step.is_a?(Call) && step.name == spec[:from] }
      return calls.map { |call| spec[:by].call(call.value) }.reduce(spec[:start], :+) if spec[:by]

      calls.filter_map { |call| spec[:path].reduce(call.value) { |value, part| value&.public_send(part) } }
        .reduce { |sum, value| Storytelling.add(sum, value) }
    end

    private

    # "tiny_agent" for TinyAgent::Trace: the first name, in snake case.
    def default_tag = @chronicle.name.to_s.split("::").first.gsub(/(?<=[a-z0-9])(?=[A-Z])/, "_").downcase

    def default_reader
      return :told unless @record
      @record[:path].split("::").last.gsub(/(?<=[a-z0-9])(?=[A-Z])/, "_").downcase.to_sym
    end

    def default_clock = (:clock if @target.method_defined?(:clock) || @target.private_method_defined?(:clock))

    # Each field is read inside the object when the story starts: by its
    # lambda, else by the object's method of that name, else by its
    # instance variable of that name; a field with none keeps its default.
    def field_readers(chronicle)
      fields = chronicle.declared_fields
      lambda do
        fields.each_with_object({}) do |(name, default), values|
          if default.is_a?(Proc) then values[name] = instance_exec(&default)
          elsif respond_to?(name, true) then values[name] = send(name)
          elsif instance_variable_defined?(:"@#{name}") then values[name] = instance_variable_get(:"@#{name}")
          end
        end
      end
    end

    def made_record
      chronicle = unnamed_record || named_record
      chronicle.fields(*@fields[0], **@fields[1]) if @fields
      chronicle
    end

    def unnamed_record = (@target.const_set(:Told, Class.new(Chronicle)) unless @record)

    def named_record
      *outer, name = @record[:path].split("::")
      parent = outer.empty? ? Object : Object.const_get(outer.join("::"))
      chronicle = parent.const_set(name, Class.new(Chronicle))
      chronicle.class_eval(&@record[:body]) if @record[:body]
      chronicle
    end

    def make_narration(chronicle)
      narration = chronicle.const_set(:Narration, Class.new(Narration))
      narration.told_with(text(:narration)) if text(:narration)
      narration.class_eval(&@narration[:body]) if @narration[:body]
      @narration[:on].define_singleton_method(@narration[:as]) { |&block| narration.narrate(only: chronicle, &block) }
    end

    def check(name)
      return if @target.method_defined?(name) || @target.private_method_defined?(name)
      raise ArgumentError, "#{@target} has no method #{name} to tell"
    end

    # One telling of one chronicle. The script's blocks run inside it
    # (instance_exec), with the Format helpers, the script's helpers,
    # chronicle, step (the call being told), calls(name), total(name) and
    # outcome.
    class Telling
      include Filling

      # A text already told, such as the outcome: shown whole, not cut.
      Whole = Data.define(:text) do
        def to_s = text
      end

      attr_reader :chronicle, :step

      def initialize(script, chronicle)
        @script = script
        @chronicle = chronicle
        extend(script.helpers)
      end

      def to_s
        lines = @script.text(:header)
        heads =
          if @script.headers.any? then @script.headers.filter_map { |line| instance_exec(&line) }
          elsif lines then Array(lines).map { |line| fill(line, header_values) }
          else ["#{kind}: #{outcome}"]
          end
        lines = chronicle.steps.each_with_index.map { |step, index| "#{index + 1}. #{line_for(step)}" }
        feet = Array(@script.text(:footer)).map { |line| fill(line, header_values) }
        [heads, lines, feet].reject(&:empty?).map { |part| part.join("\n") }.join("\n\n")
      end

      def calls(name) = chronicle.steps.select { |step| step.is_a?(Call) && step.name == name }

      def total(name) = chronicle.total(name)

      def outcome
        status = chronicle.status || :running
        saying = @script.outcomes.fetch(status) { @script.text(:outcome, status) }
        return default_outcome unless saying
        return instance_exec((status == :error) ? chronicle.error : chronicle.value, &saying) if saying.respond_to?(:call)

        extra = @script.outcome_values
        fill(saying, values.merge(extra ? instance_exec(&extra) : {}))
      end

      # What an outcome text from the file can use, with no code: the
      # members of the story's value (a Data or Struct, such as %{status}
      # and %{text}), the chronicle's fields, %{error} and %{took}.
      def values
        fields = chronicle.class.declared_fields.keys.to_h { |name| [name, chronicle.public_send(name)] }
        {**members(chronicle.value), **fields, error: chronicle.error, took: chronicle.duration && seconds(chronicle.duration)}
      end

      # What a header text from the file can use: what an outcome text can,
      # plus %{outcome} itself, %{calls.<step>} (how many calls of a step)
      # and %{chronicle.<method>}, such as %{chronicle.cost}.
      def header_values
        counts = @script.steps.keys.to_h { |name| [name, calls(name).size] }
        values.merge(outcome: Whole.new(outcome), ending: Whole.new(outcome), calls: counts, chronicle:)
      end

      private

      def line_for(step)
        @step = step
        return Chronicle::Story.new(chronicle).send(:step_line, step) unless step.is_a?(Call)

        line = @script.steps[step.name]
        return instance_exec(step.value, seconds(step.duration), *step.args, &line) if line

        text = @script.step_text(step)
        return Chronicle::Story.new(chronicle).send(:step_line, step) unless text
        fill(text, {**members(step.value), took: seconds(step.duration), args: step.args})
      end

      def members(value) = (value.is_a?(Data) || value.is_a?(Struct)) ? value.to_h : {}

      def kind = chronicle.class.name.to_s.split("::").last

      def default_outcome
        case chronicle.status
        when nil then "still running, #{plural(chronicle.steps.size, "step")} so far."
        when :error then "failed in #{seconds(chronicle.duration)}: #{chronicle.error}"
        else "#{chronicle.status} in #{seconds(chronicle.duration)}, #{plural(chronicle.steps.size, "step")}."
        end
      end
    end
  end

  # Sets where chronicle_class's chronicles are recorded, and its other
  # settings (Script#configure); without keys, back to nothing set.
  #
  #   Storytelling.configure Shop::Delivery, log: true, file: "log/deliveries.jsonl", keep_for: 7, fee: 2.5
  #   Shop::Delivery.settings[:fee] # => 2.5
  def self.configure(chronicle_class, **options)
    script = Script.for(chronicle_class) || Script.registry.values.find { |each| each.tells?(chronicle_class) }
    raise ArgumentError, "no script tells #{chronicle_class}: load it before configuring" unless script
    script.configure(**options)
  end

  # What the script for target reads and where its words are.
  def self.explain(target)
    script = Script.registry.values.find { |each| each.tells?(target) } or raise ArgumentError, "no script tells #{target}"
    script.explain
  end

  # Declares a Script for target and applies it.
  #
  # The texts are in the file named like the script (shop.rb, shop.en.yml),
  # or, for a script in one file, as YAML after its __END__.
  def self.tell(target, &block)
    script = Script.new(target)
    path = caller_locations(1, 1).first.path
    texts = path.sub(/\.rb\z/, ".en.yml")
    if File.exist?(texts) then script.read_texts(texts)
    elsif File.exist?(path) && (after_end = File.read(path).split(/^__END__\n/, 2)[1])
      script.read_texts_from(after_end, "#{path} (after __END__)")
    end
    script.instance_eval(&block)
    script.apply
    script
  end
end
