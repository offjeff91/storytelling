require "json"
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
      @helpers = Module.new
    end

    # The method that is the whole story. as: is the chronicle class; by
    # default, a new one named Told inside the target. with: gives its
    # fields, read inside the object.
    def story(name, as: nil, reader: :chronicle, with: nil, clock: nil)
      @story = {name:, as:, reader:, with:, clock:}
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

    # The text for a call of a step with no block, or nil.
    def step_text(call)
      by = @step_by[call.name]
      return text(:steps, call.name) unless by
      texts = text(:steps, call.name)
      texts && (texts[call.value.public_send(by).to_s] || texts["other"])
    end

    # A header line; without any, "Told: ok in 1.2 s, 3 steps."
    def header(&line)
      @headers << line
    end

    # How the story ended, by status: a text, or a lambda given the value
    # (the error message for :error). by: reads the status from the value,
    # a method name or a lambda; :running is the text while it runs.
    # A status with no saying here is looked up in the texts file, under
    # outcome:, and its %{name} parts filled with values (see Telling#values),
    # plus what with: returns, if given.
    def outcome(by: nil, with: nil, **sayings)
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
      @texts = YAML.load_file(file)
    end

    # The text at keys in the texts file, or nil.
    def text(*keys) = @texts&.dig(*keys.map(&:to_s))

    attr_reader :outcome_values

    # A sum over the calls of one step: by: reads each value, start: is
    # where the sum begins (0 by default; anything with +).
    def total(name, from:, by:, start: 0)
      @totals[name] = {from:, by:, start:}
    end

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
      [@story[:name], *@steps.keys].each { |name| check(name) }

      chronicle = @story[:as] || made_record
      @target.extend(Narrated) unless @target.is_a?(Narrated)
      @target.narrates(@story[:name], as: chronicle, record_to: @record_to, **@story.slice(:reader, :with, :clock))
      @steps.each_key { |name| @target.step(name) }
      Script.registry[chronicle] = self
      make_narration(chronicle) if @narration
    end

    def tell(chronicle) = Telling.new(self, chronicle).to_s

    def status_of(value)
      case @by
      when nil then :ok
      when Symbol then value.public_send(@by)
      else @by.call(value)
      end
    end

    def total_of(chronicle, name)
      spec = @totals.fetch(name) { raise ArgumentError, "#{chronicle.class} has no total named #{name}" }
      chronicle.steps.select { |step| step.is_a?(Call) && step.name == spec[:from] }
        .map { |call| spec[:by].call(call.value) }.reduce(spec[:start], :+)
    end

    private

    def made_record
      return @target.const_set(:Told, Class.new(Chronicle)) unless @record

      *outer, name = @record[:path].split("::")
      parent = outer.empty? ? Object : Object.const_get(outer.join("::"))
      chronicle = parent.const_set(name, Class.new(Chronicle))
      chronicle.class_eval(&@record[:body]) if @record[:body]
      chronicle
    end

    def make_narration(chronicle)
      narration = chronicle.const_set(:Narration, Class.new(Narration))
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
      include Format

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
        [*heads, "", *lines].join("\n")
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
        values.merge(outcome: Whole.new(outcome), calls: counts, chronicle:)
      end

      # Puts values into the %{name} parts of text. A dotted name reads
      # further in, through arrays; an array is shown joined by commas, a
      # hash as JSON, an integer with commas, and a string cut to MAX_TEXT
      # characters. A part in [brackets] is left out when any value in it
      # is nil, zero or empty: "Took 2 s[, cost $%{cost}]."
      def fill(text, values)
        text.gsub(/\[([^\[\]]*)\]/) { |part| blank_in?(part, values) ? "" : part[1..-2] }
          .gsub(/%\{([\w.]+)\}/) { shown(look_up(Regexp.last_match(1), values, text)) }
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

      def look_up(path, values, text)
        first, *rest = path.split(".")
        found = values.fetch(first.to_sym) { raise KeyError, "no value for %{#{first}} in #{text.inspect}" }
        rest.reduce(found) { |item, name| item.nil? ? nil : dig(item, name) }
      end

      def blank_in?(part, values)
        part.scan(/%\{([\w.]+)\}/).flatten.any? do |path|
          found = look_up(path, values, part)
          found.nil? || found == 0 || (found.respond_to?(:empty?) && found.empty?)
        end
      end

      def members(value) = (value.is_a?(Data) || value.is_a?(Struct)) ? value.to_h : {}

      def dig(item, name)
        case item
        when Array then item.map { |each| dig(each, name) }
        when Hash then item[name.to_sym]
        else item.public_send(name)
        end
      end

      def shown(item)
        case item
        when Array then item.map { |each| shown(each) }.join(", ")
        when Hash then JSON.generate(item)
        when Integer then number(item)
        when String then cut(item)
        else item.to_s
        end
      end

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

  # Declares a Script for target and applies it.
  def self.tell(target, &block)
    script = Script.new(target)
    texts = caller_locations(1, 1).first.path.sub(/\.rb\z/, ".en.yml")
    script.read_texts(texts) if File.exist?(texts)
    script.instance_eval(&block)
    script.apply
    script
  end
end
