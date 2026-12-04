module Storytelling
  # Where finished subjects go: a recorder is any object with
  # record(subject). Three come with storytelling:
  #
  #   Memory     keeps the last ones in memory, for the console and tests
  #   Log        writes each one's story to a Logger: the verbose mode
  #   JsonLines  saves them to a file, deleting the ones older than keep_for days
  #
  # Each needs a little of the subject: Log its story (and ok?, if it has
  # one), JsonLines its to_h. To keep them elsewhere, such as a database
  # table, write a class with record(subject).
  module Recorders
    # The recorders for the usual settings, which fit in a YAML file:
    #
    #   log       true to write each story to logger ($stdout by default),
    #             each entry starting with [tag]
    #   file      a JSON Lines file to save each subject in
    #   keep_for  days to keep in file; without it, every line is kept
    #   load      rebuilds a record read from file, such as Order.method(:from_h)
    def self.build(log: false, logger: nil, tag: nil, file: nil, keep_for: nil, load: nil)
      raise ArgumentError, "keep_for: needs file: to know which file to clean" if keep_for && !file

      recorders = []
      recorders << Log.new(logger || ::Logger.new($stdout), tag:) if log
      recorders << JsonLines.new(file, keep_for:, load:) if file
      recorders
    end

    # Hands subject to every recorder. One that raises does not stop the
    # others, nor the caller: watching must never break the work watched.
    def self.record(subject, to:)
      to.each do |recorder|
        recorder.record(subject)
      rescue => e
        warn "storytelling: #{recorder.class} could not record a #{subject.class}: #{e.class}: #{e.message}"
      end
      nil
    end
  end
end
