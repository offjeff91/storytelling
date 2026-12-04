require_relative "storytelling/version"
require_relative "storytelling/format"
require_relative "storytelling/story"
require_relative "storytelling/told"
require_relative "storytelling/filling"
require_relative "storytelling/call"
require_relative "storytelling/plain"
require_relative "storytelling/chronicle"
require_relative "storytelling/narrator"
require_relative "storytelling/narrated"
require_relative "storytelling/script"
require_relative "storytelling/narration"
require_relative "storytelling/watch"
require_relative "storytelling/recorders"
require_relative "storytelling/recorders/memory"
require_relative "storytelling/recorders/log"
require_relative "storytelling/recorders/json_lines"

# Telling, in plain English, what was done in steps.
#
# Format reads numbers, times and texts; Story is the base for a story of
# any subject with steps; Narrator wraps the work a story is about;
# Recorders keep finished subjects. And below: code that did something worth telling
# publishes it, and code that wants to know listens for the length of a block.
#
#   heard = Storytelling.listen { checkout(order) }
#   heard # => everything published while checkout ran
#
# The code inside the block does not know it is heard. The listeners live
# in fiber storage, so each request or thread hears only its own work, and
# a thread or fiber started inside the block is heard too: it inherits
# that storage. Blocks may nest; each one hears what is published inside.
module Storytelling
  LISTENERS = :storytelling_listeners

  # a + b, or for Data, a new one with each member added.
  def self.add(a, b)
    return a + b unless a.is_a?(Data)
    a.class.new(**a.to_h.to_h { |key, value| [key, add(value, b.public_send(key))] })
  end

  # Runs the block and returns what was published while it ran, in order.
  def self.listen
    heard = []
    outer = Fiber[LISTENERS] || []
    Fiber[LISTENERS] = outer + [heard]
    yield
    heard
  ensure
    Fiber[LISTENERS] = outer
  end

  # listen, kept as a Narration: the stories, and the block's value.
  def self.narrate(only: nil, &block)
    Narration.narrate(only:, &block)
  end

  # Hands subject to every block listening now; with none, does nothing.
  def self.publish(subject)
    (Fiber[LISTENERS] || []).each { |heard| heard << subject }
    nil
  end
end
