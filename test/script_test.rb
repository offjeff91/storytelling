require "test_helper"
require "json"

class ScriptTest < Minitest::Test
  Receipt = Data.define(:amount)
  Result = Struct.new(:status, :days)

  # A class with no storytelling in it.
  class Post
    def initialize(number, days: 1)
      @number = number
      @days = days
    end

    def call
      pay(10)
      ship("Post")
      Result.new(status: (@days > 3) ? :timeout : :ok, days: @days)
    end

    def pay(amount) = Receipt.new(amount: amount * 2)

    private

    def ship(carrier) = carrier.upcase
  end

  Storytelling.tell Post do
    story :call, reader: :delivery, with: -> { {} }

    step(:pay) { |receipt, took| "Paid #{receipt.amount} (#{took})." }
    step(:ship) { |label, _took, carrier| "Shipped with #{carrier} as #{label}." }

    outcome by: :status,
      ok: "Delivered.",
      timeout: ->(result) { "The post took #{plural(result.days, "day")}." },
      error: ->(message) { "Failed: #{message}" }

    total :paid, from: :pay, by: ->(receipt) { receipt.amount }
    total "pay.amount"
  end

  def test_the_class_keeps_its_methods_and_their_visibility
    post = Post.new(1)

    assert_equal Receipt.new(amount: 4), post.pay(2)
    assert_includes Post.private_instance_methods, :ship
    assert_equal :ok, post.call.status
  end

  def test_the_story_reads_as_the_script_says
    post = Post.new(1)
    post.call

    assert_match(/\ATold: Delivered\.\n\n1\. Paid 20 \(\d+ ms\)\.\n2\. Shipped with Post as POST\.\z/, post.delivery.story)
    assert_equal 20, post.delivery.total(:paid)
    assert_equal 20, post.delivery.paid
    assert_equal 20, post.delivery.amount
  end

  def test_data_values_add_member_by_member
    assert_equal Receipt.new(amount: 5), Storytelling.add(Receipt.new(amount: 2), Receipt.new(amount: 3))
  end

  def test_the_outcome_is_chosen_by_the_value
    post = Post.new(1, days: 5)
    post.call

    assert_equal :timeout, post.delivery.status
    assert_equal "Told: The post took 5 days.", post.delivery.story.lines.first.chomp
  end

  def test_a_chronicle_read_back_from_json_tells_the_same_story
    post = Post.new(1, days: 5)
    post.call
    json = JSON.parse(JSON.generate(post.delivery.to_h), symbolize_names: true)

    assert_equal post.delivery.story, Post::Told.from_h(json).story
  end

  class Parcel
    def call = Result.new(status: @status, days: 4)

    def initialize(status) = @status = status
  end

  Storytelling.tell Parcel do
    story :call
    texts "fixtures/parcel.en.yml"
    outcome by: :status
  end

  def test_outcomes_can_come_from_a_texts_file
    late = Parcel.new(:late)
    late.call
    lost = Parcel.new(:lost)
    lost.call
    odd = Parcel.new(:odd)
    odd.call

    assert_equal "Told: Late by 4 days.", late.chronicle.story.lines.first.chomp
    assert_equal "Told: Lost.", lost.chronicle.story.lines.first.chomp
    assert_match(/\ATold: odd in/, odd.chronicle.story)
  end

  def test_a_missing_method_fails_when_the_script_loads
    error = assert_raises(ArgumentError) do
      Storytelling.tell(Class.new { def call = 1 }) do
        story :call
        step(:sned) { "" }
      end
    end

    assert_match(/no method sned/, error.message)
  end

  def test_helpers_and_headers
    klass = Class.new do
      def self.name = "Job"

      def call = work

      def work = 3
    end
    Storytelling.tell klass do
      story :call
      step(:work) { |n| "Worked #{twice(n)}." }
      header { "Job: #{outcome}" }
      helpers { define_method(:twice) { |n| n * 2 } }
    end
    job = klass.new
    job.call

    assert_match(/\AJob: ok in .*\n\n1\. Worked 6\.\z/, job.chronicle.story)
  end

  module Shop
    class Packer
      def call = pack(3)

      def pack(boxes) = boxes
    end
  end

  MEMORY = Storytelling::Recorders::Memory.new

  Storytelling.tell Shop::Packer do
    record "ScriptTest::Shop::Packing" do
      fields boxes: 0

      def packed = total(:packed)
    end
    story :call
    step :pack
    total :packed, from: :pack, by: ->(boxes) { boxes }
    narration on: Shop do
      private

      def summary = "#{total(:packed)} boxes in all."
    end
    record_to { [MEMORY] }
  end

  def test_record_narration_and_record_to
    narration = Shop.narrate { 2.times { Shop::Packer.new.call } }

    assert_equal [Shop::Packing, Shop::Packing], narration.subjects.map(&:class)
    assert_equal 3, narration.subjects.first.packed
    assert_equal "6 boxes in all.", narration.to_s.lines.last
    assert_equal narration.subjects, MEMORY.records.last(2)
  end

  def test_configure_records_without_record_to_and_keeps_settings
    memory = Storytelling::Recorders::Memory.new
    Storytelling.configure(Post::Told, recorders: [memory], fee: 2.5)
    post = Post.new(1)
    post.call

    assert_equal [post.delivery], memory.records
    assert_equal 2.5, post.delivery.settings[:fee]
  ensure
    Storytelling.configure(Post::Told)
  end

  def test_configure_needs_a_script
    assert_raises(ArgumentError) { Storytelling.configure(Storytelling::Chronicle, log: true) }
  end
end
