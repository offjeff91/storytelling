module Storytelling
  class Chronicle
    # The story a chronicle tells when its class declares none: what it is,
    # how it ended, where the time went when one step took most of it, then
    # one line per step. Calls of the same method in a row share a line.
    #
    #   Checkout: ok in 1.2 s, 4 steps.
    #   Most of the time (75%) went to pay.
    #
    #   1. pay(#<Order 42>) took 900 ms: #<Receipt 7>
    #   2. ship called 3 times, with "Post", "Air" and "Sea", 300 ms in all.
    class Story < Storytelling::Story
      # A step taking at least this share of the time is named in the header.
      MOST = 0.5

      header { "#{kind}: #{outcome}" }
      header { where_the_time_went }

      step(Call) do |call|
        "#{call.name}(#{cut(call.args.map(&:inspect).join(", "), 80)}) took #{seconds(call.duration)}: #{cut(call.value.inspect)}"
      end

      step(Object) do |other|
        other.respond_to?(:duration) ? "#{kind_of(other)} took #{seconds(other.duration)}" : kind_of(other)
      end

      private

      def step_texts
        subject.steps.chunk_while { |a, b| a.is_a?(Call) && b.is_a?(Call) && a.name == b.name }
          .map { |run| (run.size > 1) ? calls_line(run) : step_line(run.first) }
      end

      def calls_line(calls)
        arguments = list(calls.map { |call| call.args.map(&:inspect).join(", ") }.uniq.first(5))
        total = calls.sum { |call| call.duration.to_f }
        "#{calls.first.name} called #{calls.size} times, with #{cut(arguments)}, #{seconds(total)} in all."
      end

      # Names the step, or the method called again and again, that took
      # most of the time; nothing when the time was shared.
      def where_the_time_went
        total = subject.duration
        return if total.nil? || total.zero? || subject.steps.size < 2
        name, spent = subject.steps.select { |step| step.respond_to?(:duration) }
          .group_by { |step| step.is_a?(Call) ? step.name : kind_of(step) }
          .transform_values { |steps| steps.sum { |step| step.duration.to_f } }
          .max_by { |_, time| time }
        "Most of the time (#{(spent / total * 100).round}%) went to #{name}." if spent && spent / total >= MOST
      end

      def kind = kind_of(subject)

      def kind_of(object) = object.class.name.to_s.split("::").last || object.class.to_s

      def outcome
        case subject.status
        when nil then "still running, #{plural(subject.steps.size, "step")} so far."
        when :error then "failed in #{seconds(subject.duration)}: #{subject.error}"
        else "#{subject.status} in #{seconds(subject.duration)}, #{plural(subject.steps.size, "step")}."
        end
      end
    end
  end
end
