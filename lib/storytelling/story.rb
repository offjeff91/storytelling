module Storytelling
  # Tells anything done in steps in plain English: some header lines, a
  # blank line, then one numbered line per step. The subject only needs a
  # steps method. A subclass declares the lines:
  #
  #   class OrderStory < Storytelling::Story
  #     header { "Order #{subject.number}" }
  #     step(Paid) { |paid| "Paid #{paid.amount}." }
  #     step(Shipped) { |shipped| "Shipped with #{shipped.carrier}." }
  #   end
  #
  #   OrderStory.new(order).to_s
  #
  # Each block runs inside the story (instance_exec), so it can call
  # subject, the Format methods and the subclass's private methods.
  # The declarations belong to the class that makes them: a subclass of
  # OrderStory would start with none.
  class Story
    include Format

    class << self
      # A line of the header, in the order declared.
      def header(&block)
        headers << block
      end

      # How to tell a step of this class.
      def step(type, &block)
        step_lines[type] = block
      end

      def headers
        @headers ||= []
      end

      def step_lines
        @step_lines ||= {}
      end
    end

    def initialize(subject)
      @subject = subject
    end

    def to_s
      lines = self.class.headers.map { |header| instance_exec(&header) }
      lines << ""
      lines.concat(subject.steps.each_with_index.map { |step, index| "#{index + 1}. #{step_line(step)}" })
      lines.join("\n")
    end

    private

    attr_reader :subject

    # The line declared for the step's class, or for its nearest ancestor,
    # so step(Object) tells any step no other line does.
    def step_line(step)
      type = step.class.ancestors.find { |ancestor| self.class.step_lines.key?(ancestor) }
      raise ArgumentError, "#{self.class} does not know how to tell a #{step.class}" unless type
      instance_exec(step, &self.class.step_lines[type])
    end
  end
end
