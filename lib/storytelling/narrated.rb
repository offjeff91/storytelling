module Storytelling
  # Narration by declaration. A class says which method is the story and
  # which are its steps; storytelling wraps them and keeps the record:
  #
  #   class Checkout
  #     extend Storytelling::Narrated
  #
  #     narrates :call, with: -> { {number: @order.number} }
  #     step :pay
  #     step :ship
  #
  #     def call = (pay; ship; :shipped)
  #   end
  #
  #   checkout.call
  #   checkout.chronicle.story # => "Chronicle: ok in 1.2 s, 2 steps. ..."
  #
  # Each declaration prepends a method that runs the class's own through
  # super, so Checkout.ancestors shows where the wrapping lives. What the
  # code shows is taken from it: start, end and duration, how it ended
  # (the value, or the error, raised again), every step with its
  # arguments, value and duration, in order. The class gives only what code
  # cannot show: the chronicle's class and its fields (as:, with:), and how
  # a step's call becomes a step (a step class with from_call).
  module Narrated
    # Fiber storage for the chronicle being filled, so a step finds it
    # without anyone passing it along.
    CURRENT = :storytelling_current_chronicle

    def self.extended(base)
      base.include(Narrator)
    end

    # The method is the whole story. Calling it builds an as chronicle
    # (with with's fields, read inside the object), keeps it in reader, and
    # runs the method inside narrate, so the chronicle hears how it ended
    # and is published. clock: names a method returning a clock, for tests.
    # record_to:, a callable returning recorders, hands them the chronicle
    # once it ends (Recorders.record), also when the method raised.
    def narrates(name, as: Chronicle, with: nil, reader: :chronicle, clock: nil, record_to: nil)
      attr_reader reader
      variable = :"@#{reader}"
      hidden = private_method_defined?(name)

      narrated_methods.module_eval do
        define_method(:storytelling_clock) { clock ? send(clock) : -> { Time.now } }
        private :storytelling_clock

        define_method(name) do |*args, **kwargs, &block|
          outer = Fiber[CURRENT]
          now = storytelling_clock
          fields = with ? instance_exec(&with) : {}
          chronicle = instance_variable_set(variable, as.new(started_at: now.call, **fields))
          Fiber[CURRENT] = chronicle
          narrate(chronicle, clock: now) { super(*args, **kwargs, &block) }
        ensure
          Fiber[CURRENT] = outer
          Recorders.record(chronicle, to: record_to.call) if record_to && chronicle
        end
        private name if hidden
      end
    end

    # Each call of the method, while a story runs, is one of its steps:
    # as.from_call(args:, value:, duration:) when as is given, a Call
    # otherwise. Outside a story it just runs. A step keeps the visibility of
    # the method it wraps; declared before the method exists, it is private.
    def step(name, as: nil)
      hidden = !public_method_defined?(name)
      narrated_methods.module_eval do
        define_method(name) do |*args, **kwargs, &block|
          chronicle = Fiber[CURRENT]
          return super(*args, **kwargs, &block) unless chronicle

          clock = respond_to?(:storytelling_clock, true) ? storytelling_clock : -> { Time.now }
          value, duration = timed(clock:) { super(*args, **kwargs, &block) }
          chronicle.steps << (as ? as.from_call(args:, value:, duration:) : Call.new(name:, args:, value:, duration:))
          value
        end
        private name if hidden
      end
    end

    private

    # One module per class, prepended once, holding every wrapper.
    def narrated_methods
      @narrated_methods ||= begin
        methods = Module.new
        label = "#{self}::Narrated"
        methods.define_singleton_method(:inspect) { label }
        prepend(methods)

        methods
      end
    end
  end
end
