require "test_helper"

class FormatTest < Minitest::Test
  Format = Storytelling::Format

  def test_quote_wraps_the_text_in_double_quotes
    assert_equal %("Hello"), Format.quote("Hello")
  end

  def test_cut_keeps_short_texts_and_cuts_long_ones
    assert_equal "a" * 200, Format.cut("a" * 200)
    assert_equal "#{"a" * 200}...", Format.cut("a" * 201)
    assert_equal "abc...", Format.cut("abcdef", 3)
  end

  def test_seconds_reads_milliseconds_under_one_second
    assert_equal "0 ms", Format.seconds(0)
    assert_equal "301 ms", Format.seconds(0.3012)
    assert_equal "1.0 s", Format.seconds(1)
    assert_equal "2.5 s", Format.seconds(2.46)
  end

  def test_number_puts_commas_between_thousands
    assert_equal ["0", "999", "1,000", "1,234,567"], [0, 999, 1_000, 1_234_567].map { |n| Format.number(n) }
  end

  def test_plural_adds_an_s_unless_there_is_one
    assert_equal ["0 tool runs", "1 tool run", "2 tool runs"], [0, 1, 2].map { |n| Format.plural(n, "tool run") }
  end

  def test_included_the_methods_are_private
    reader = Class.new { include Storytelling::Format }.new

    assert_equal "1.5 s", reader.send(:seconds, 1.5)
    refute_respond_to reader, :seconds
  end

  def test_list_reads_like_a_sentence
    assert_equal ["", "rent", "rent and pets", "rent, groceries and pets", "rent or pets"],
      [[], ["rent"], %w[rent pets], %w[rent groceries pets]].map { |items| Storytelling::Format.list(items) } +
        [Storytelling::Format.list(%w[rent pets], last: "or")]
  end

  def test_article_follows_the_first_sound
    assert_equal ["a step", "an error", "an hour", "a user", "an umbrella", "a unicorn"],
      %w[step error hour user umbrella unicorn].map { |word| Storytelling::Format.article(word) }
  end

  def test_ordinal
    assert_equal %w[1st 2nd 3rd 4th 11th 12th 13th 21st 102nd 111th],
      [1, 2, 3, 4, 11, 12, 13, 21, 102, 111].map { |n| Storytelling::Format.ordinal(n) }
  end

  def test_ago_uses_the_largest_whole_unit
    now = Time.utc(2026, 12, 4, 12)
    assert_equal ["just now", "1 minute ago", "3 hours ago", "yesterday", "3 days ago", "2 weeks ago"],
      [30, 90, 3 * 3600, 30 * 3600, 3 * 86_400, 15 * 86_400].map { |back| Storytelling::Format.ago(now - back, now:) }
  end
end
