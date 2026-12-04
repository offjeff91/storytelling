module Storytelling
  # Tells a block without any declaration: every method of your code that
  # the block calls, down to depth levels, becomes a Call, in the order the
  # calls began.
  #
  #   puts Storytelling.watch { Checkout.new(order).call }
  #
  #   Watched: ok in 1.2 s, 4 steps.
  #
  #   1. Checkout#initialize(#<Order 42>) took 0 ms: #<Order 42>
  #   2. Checkout#call() took 1.2 s: :sent
  #   3. Checkout#pay(1250) took 800 ms: #<Receipt 7>
  #   4. Checkout#ship("Post") took 400 ms: :sent
  #
  # It listens with TracePoint, for Ruby methods (not C ones, such as
  # attr_reader) defined in files under root and outside any gem, and
  # only in the thread that called watch. That costs time on every method
  # call while the block runs: watch is for exploring code, narrates for
  # code that runs every day.
  module Watch
    # The record of one watched block: a Chronicle of Calls.
    class Watched < Chronicle; end

    GEMS = %r{/gems/|/ruby/\d}

    module_function

    def watch(root: Dir.pwd, depth: 2)
      chronicle = Watched.new(started_at: Time.now)
      value = record(chronicle.steps, root: File.expand_path(root), depth:) { yield }
      chronicle.finished(value, at: Time.now)
      Narration.new([chronicle], value:)
    rescue => error
      chronicle.failed(error, at: Time.now)
      raise
    end

    # Fills steps while the block runs. A call is kept when its method is
    # ours; open holds, for each method running, its step's index (nil
    # when not kept) and when it began.
    def record(steps, root:, depth:)
      thread = Thread.current
      open = []
      own = ->(path) { path.start_with?(root) && !path.match?(GEMS) && !path.start_with?(__dir__) }

      trace = TracePoint.new(:call, :return) do |point|
        next unless Thread.current == thread && own.call(point.path)

        if point.event == :call
          kept = open.count { |index, _| index } < depth
          steps << started(point) if kept
          open << [kept ? steps.size - 1 : nil, now]
        elsif (entry = open.pop) && entry.first
          index, began = entry
          steps[index] = steps[index].with(value: point.return_value, duration: now - began)
        end
      end
      trace.enable { yield }
    end

    def started(point)
      Call.new(name: :"#{owner(point)}#{point.method_id}", args: arguments(point), value: nil, duration: nil)
    end

    # The values of the method's parameters, read from its binding.
    def arguments(point)
      point.parameters.filter_map do |kind, name|
        next unless name && %i[req opt key keyreq].include?(kind)
        point.binding.local_variable_get(name)
      end
    end

    # "Checkout#" for an instance method, "Checkout." for a class method.
    def owner(point)
      owner = point.defined_class
      owner.singleton_class? ? "#{owner.attached_object}." : "#{owner.name}#"
    end

    def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  end

  # Watch.watch: a Narration of one Watched chronicle.
  def self.watch(...) = Watch.watch(...)
end
