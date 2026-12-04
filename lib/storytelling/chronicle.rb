require "time"

module Storytelling
  # The record of one piece of work done in steps: when it started and
  # ended, how it ended, and its steps in order. It is the subject narrate
  # expects, and it turns into a plain hash and back, for JsonLines.
  #
  #   class Delivery < Storytelling::Chronicle
  #     def initialize(address:, **chronicle)
  #       super(**chronicle)
  #       @address = address
  #     end
  #   end
  #
  #   delivery = Delivery.new(address: "Main St", started_at: Time.now)
  #   delivery.steps << Packed.new(boxes: 2)
  #
  # A subclass adds its own fields, and says how they and its steps turn
  # into hashes (see to_h and from_h below).
  class Chronicle
    attr_reader :started_at, :finished_at, :status, :error, :steps

    def initialize(started_at:, steps: [], finished_at: nil, status: nil, error: nil)
      @started_at = started_at
      @steps = steps
      @finished_at = finished_at
      @status = status
      @error = error
    end

    # error is a message, kept when status is :error.
    def finish(status, at:, error: nil)
      @status = status
      @finished_at = at
      @error = error
    end

    # What narrate calls when the work returns value. The status is
    # status_of(value): :ok unless a subclass reads it from the value.
    def finished(value, at:)
      finish(status_of(value), at:)
    end

    # What narrate calls when the work raises.
    def failed(error, at:)
      finish(:error, at:, error: "#{error.class}: #{error.message}")
    end

    def ok?
      status == :ok
    end

    # In plain English. Without a story of its own, a subclass tells the
    # default one, Chronicle::Story.
    def story
      Chronicle::Story.new(self).to_s
    end

    # Seconds from start to end, or nil while it runs.
    def duration
      finished_at && finished_at - started_at
    end

    # Only strings, numbers, booleans, nil, arrays and hashes, ready for
    # JSON. A subclass merges its own fields into super.
    def to_h
      {
        status: status&.to_s, error:,
        started_at: started_at.iso8601(6), finished_at: finished_at&.iso8601(6),
        steps: steps.map { |step| step_to_h(step) }
      }
    end

    # Rebuilds a chronicle from to_h, read back with symbol keys. A
    # subclass adds its fields with fields_from_h and rebuilds its steps
    # with step_from_h.
    def self.from_h(hash)
      new(
        started_at: Time.iso8601(hash[:started_at]),
        finished_at: hash[:finished_at] && Time.iso8601(hash[:finished_at]),
        status: hash[:status]&.to_sym, error: hash[:error],
        steps: hash[:steps].map { |step| step_from_h(step) },
        **fields_from_h(hash)
      )
    end

    # The subclass's own keyword arguments for new, read from the hash.
    def self.fields_from_h(_hash) = {}

    # A step back from its hash; by default, the hash itself.
    def self.step_from_h(step) = step

    private

    def status_of(_value) = :ok

    # A step as a hash; by default, its own to_h.
    def step_to_h(step) = step.to_h
  end
end

require_relative "chronicle/story"
