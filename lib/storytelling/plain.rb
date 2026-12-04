require "time"

module Storytelling
  # Turns values into what JSON can hold, and back, so a chronicle saves
  # its fields and steps without writing to_h or from_h:
  #
  #   Plain.dump(Paid.new(amount: 10, via: :card))
  #   # => {type: "Paid", amount: 10, via: ":card"}
  #   Plain.load({type: "Paid", amount: 10, via: ":card"})
  #   # => #<data Paid amount=10, via=:card>
  #
  # A Data or Struct object keeps its class name in type, and its own to_h decides
  # what is saved. A symbol is saved as ":name": a string that looks like
  # one comes back as a symbol. A time is saved as ISO 8601 and stays a
  # string, as only the chronicle knows which strings are times. Loading
  # only builds Data and Struct classes, never any other constant named in a file.
  module Plain
    SYMBOL = /\A:\w+\z/

    module_function

    def dump(value)
      case value
      when Data, Struct then {type: value.class.name, **dump(value.to_h)}
      when Hash then value.to_h { |key, item| [key, dump(item)] }
      when Array then value.map { |item| dump(item) }
      when Symbol then ":#{value}"
      when Time then value.iso8601(6)
      else value
      end
    end

    def load(value)
      case value
      when Hash then value.key?(:type) ? build(value) : value.transform_values { |item| load(item) }
      when Array then value.map { |item| load(item) }
      when SYMBOL then value.delete_prefix(":").to_sym
      else value
      end
    end

    def build(hash)
      type = Object.const_get(hash[:type])
      plain = type.is_a?(Class) && (type < Data || type < Struct)
      raise ArgumentError, "#{hash[:type]} is not a Data or Struct class" unless plain
      type.new(**load(hash.except(:type)))
    end
    private_class_method :build
  end
end
