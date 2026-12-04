# A coffee shop in one file: the app, its story and its words.
#
#   ruby examples/coffee_shop.rb
#
# Each order takes the payment, then makes each drink. Nothing in the
# Order class knows about storytelling: the script below tells it from
# outside, and the words are after __END__, at the bottom of this file.
require "bundler/inline"

gemfile do
  source "https://rubygems.org"
  gem "storytelling", path: File.expand_path("..", __dir__)
end

module CoffeeShop
  MENU = {"espresso" => 2.5, "latte" => 3.8, "cappuccino" => 3.5, "mocha" => 4.2}
  MILK = %w[latte cappuccino mocha]

  # charged is what was taken: the amount, or 0 when the card was declined.
  Payment = Data.define(:status, :amount, :charged)
  Drink = Data.define(:status, :name, :seconds)
  Served = Data.define(:status, :drinks)

  # The shop's stock, shared by every order.
  class Counter
    attr_reader :milk

    def initialize(milk:) = @milk = milk

    def take_milk
      return false if @milk.zero?
      @milk -= 1
      true
    end
  end

  # One order: pay, then make each drink. Returns what was served.
  class Order
    def initialize(customer, drinks, counter:)
      @customer = customer
      @drinks = drinks
      @counter = counter
      @total = drinks.sum { |name| MENU.fetch(name, 0) }
    end

    def call
      unknown = @drinks.find { |name| !MENU.key?(name) }
      raise ArgumentError, "#{unknown} is not on the menu" if unknown

      payment = pay(@total)
      return Served.new(status: :declined, drinks: []) if payment.status == :declined

      made = @drinks.map { |name| make(name) }.select { |drink| drink.status == :made }
      status = (made.size == @drinks.size) ? :ok : :partly
      Served.new(status:, drinks: made.map(&:name))
    end

    private

    def pay(amount)
      sleep 0.05
      status = (@customer == "Bruno") ? :declined : :paid
      Payment.new(status:, amount:, charged: (status == :paid) ? amount : 0)
    end

    def make(name)
      return Drink.new(status: :no_milk, name:, seconds: 0) if MILK.include?(name) && !@counter.take_milk

      seconds = (name == "espresso") ? 0.05 : 0.1
      sleep seconds
      Drink.new(status: :made, name:, seconds:)
    end
  end

  # The story of an order. Each line here is a key after __END__.
  Storytelling.tell Order do
    story_for :call, keep: [:customer, :total], header: true, footer: true do
      ending by: :status

      step :pay, by: :status
      step :make, by: :status

      total_of pay: :charged
    end
  end
end

counter = CoffeeShop::Counter.new(milk: 2)
orders = [
  ["Ana", %w[latte espresso]],
  ["Bruno", %w[mocha]],
  ["Carla", %w[cappuccino latte]],
  ["Davi", %w[tea]]
]

# narrate hears every order told inside the block, then sums them up.
narration = CoffeeShop.narrate do
  orders.each do |customer, drinks|
    CoffeeShop::Order.new(customer, drinks, counter:).call
  rescue ArgumentError
    # The story already tells the failure; the shop moves on.
  end
end

puts narration

__END__
call:
  header:
    - "Order for %{customer}[, $%{total}]"
    - "%{ending}"
  footer:
    - "[Took %{took}; ]drinks asked: %{calls.make}[, charged: $%{chronicle.charged}]."
  ending by status:
    ok: "Served: %{drinks}."
    partly: "Served only: %{drinks}."
    declined: "The card was declined; nothing was made."
    error: "Failed: %{error}"
    running: "Still making."

  pay:
    by status:
      paid: "Charged $%{amount} (%{took})."
      declined: "The card was declined for $%{amount}."

  make:
    by status:
      made: "Made the %{name} (%{took})."
      no_milk: "No milk left for the %{name}."

narration:
  last line: "In total: %{count} orders, %{took}, charged $%{total.charged}."
  when none: "No orders today."
