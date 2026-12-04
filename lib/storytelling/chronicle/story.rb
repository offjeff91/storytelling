module Storytelling
  class Chronicle
    # The story a chronicle tells when its class declares none: what it is,
    # how it ended, then one line per step.
    #
    #   Checkout: ok in 1.2 s, 2 steps.
    #
    #   1. pay(#<Order 42>) took 900 ms: #<Receipt 7>
    #   2. ship(#<Order 42>) took 300 ms: :shipped
    class Story < Storytelling::Story
      header { "#{kind}: #{outcome}" }

      step(Call) do |call|
        "#{call.name}(#{call.args.map(&:inspect).join(", ")}) took #{seconds(call.duration)}: #{cut(call.value.inspect)}"
      end

      step(Object) do |other|
        other.respond_to?(:duration) ? "#{kind_of(other)} took #{seconds(other.duration)}" : kind_of(other)
      end

      private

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
