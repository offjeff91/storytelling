module Storytelling
  # One call to a method that Narrated#step wraps without a step class: its
  # name, arguments, value and the seconds it took. Saved through Plain, so
  # Data and Struct values come back as themselves; anything else is saved
  # as its to_s.
  Call = Data.define(:name, :args, :value, :duration)
end
