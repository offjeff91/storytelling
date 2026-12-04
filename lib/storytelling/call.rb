module Storytelling
  # One call to a method that Narrated#step wraps without a step class: its
  # name, arguments, value and the seconds it took. to_h keeps arguments and
  # value as inspect strings, so any of them fits in JSON.
  Call = Data.define(:name, :args, :value, :duration) do
    def to_h
      {type: "call", name: name.to_s, args: args.map(&:inspect), value: value.inspect, duration:}
    end
  end
end
