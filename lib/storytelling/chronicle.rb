require "time"

module Storytelling
  # The record of one piece of work done in steps: when it started and
  # ended, how it ended, and its steps in order. It is the subject narrate
  # expects, and it turns into a plain hash and back, for JsonLines.
  #
  #   class Delivery < Storytelling::Chronicle
  #     fields :address, boxes: 1
  #   end
  #
  #   delivery = Delivery.new(address: "Main St", started_at: Time.now)
  #   delivery.steps << Packed.new(boxes: 2)
  #
  # A subclass declares its fields; new takes them, readers read them, and
  # to_h and from_h save and load them with the steps (see Plain).
  class Chronicle
    REQUIRED = Object.new.freeze

    attr_reader :started_at, :finished_at, :status, :error, :steps, :value

    # fields :name declares a required field, fields name: default an
    # optional one. Each gets a reader.
    def self.fields(*required, **optional)
      own_fields.merge!(required.to_h { |name| [name, REQUIRED] }, optional)
      attr_reader(*required, *optional.keys)
    end

    # Every field, the parent class's first, with its default.
    def self.declared_fields
      inherited = (superclass < Chronicle) ? superclass.declared_fields : {}
      inherited.merge(own_fields)
    end

    # The settings given to Storytelling.configure for this class.
    def self.settings = Script.for(self)&.settings || {}

    def self.own_fields = @own_fields ||= {}
    private_class_method :own_fields

    def initialize(started_at:, steps: [], finished_at: nil, status: nil, error: nil, value: nil, **fields)
      @started_at = started_at
      @value = value
      @steps = steps
      @finished_at = finished_at
      @status = status
      @error = error
      assign(fields)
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
      @value = value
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
      script ? script.text_of(self) : Chronicle::Story.new(self).to_s
    end

    # A total its script declares (Script#total), such as tokens used.
    def total(name)
      raise ArgumentError, "#{self.class} has no script to total #{name}" unless script

      script.total_for(self, name)
    end

    # The settings given to Storytelling.configure for its class.
    def settings = self.class.settings

    # The Script told for this class or a parent, or nil.
    def script = Script.for(self.class)

    # Seconds from start to end, or nil while it runs.
    def duration
      finished_at && finished_at - started_at
    end

    # Only strings, numbers, booleans, nil, arrays and hashes, ready for
    # JSON: the fields and the steps go through Plain.dump.
    def to_h
      fields = self.class.declared_fields.keys.to_h { |name| [name, Plain.dump(public_send(name))] }
      fields.merge(
        status: status&.to_s, error:, value: Plain.dump(value),
        started_at: started_at.iso8601(6), finished_at: finished_at&.iso8601(6),
        steps: Plain.dump(steps)
      )
    end

    # Rebuilds a chronicle from to_h, read back with symbol keys.
    def self.from_h(hash)
      new(
        started_at: Time.iso8601(hash[:started_at]),
        finished_at: hash[:finished_at] && Time.iso8601(hash[:finished_at]),
        status: hash[:status]&.to_sym, error: hash[:error], value: Plain.load(hash[:value]),
        steps: Plain.load(hash[:steps]),
        **declared_fields.keys.select { |name| hash.key?(name) }.to_h { |name| [name, Plain.load(hash[name])] }
      )
    end

    private

    def status_of(value) = script ? script.status_of(value) : :ok

    def assign(values)
      unknown = values.keys - self.class.declared_fields.keys
      raise ArgumentError, "unknown field: #{unknown.join(", ")}" if unknown.any?

      self.class.declared_fields.each do |name, default|
        value = values.fetch(name) do
          raise ArgumentError, "missing field: #{name}" if default.equal?(REQUIRED)
          default unless default.is_a?(Proc)
        end
        instance_variable_set(:"@#{name}", value)
      end
    end
  end
end

require_relative "chronicle/story"
