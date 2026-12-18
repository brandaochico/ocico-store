# frozen_string_literal: true

require 'solidus_starter_frontend_spec_helper'

# The price range under "Filtros"/"Ordenar" (price_range_controller.js): the
# slider and "Valor personalizado" kept in sync, and the grid refreshed in
# place, without a reload, after each change.
RSpec.describe 'Price range', type: :system, js: true do
  let!(:store) { create(:store) }

  before do
    { "Pikachu" => 79.9, "Arcanine" => 129.9, "Charizard" => 899.9, "Mew" => 1_299.9 }.each do |name, price|
      create(:product, name:, price:)
    end
    visit products_path
  end

  def names = all("#products-results .product-card_header a").map(&:text)
  def min_label = find("[data-price-range-target=minLabel]").text
  def max_label = find("[data-price-range-target=maxLabel]").text

  it "starts at R$0 to R$10.000, listing everything" do
    expect(min_label).to eq("R$0")
    expect(max_label).to eq("R$10.000")
    expect(names).to contain_exactly("Pikachu", "Arcanine", "Charizard", "Mew")
  end

  it "snaps the handles to the stops and refreshes the grid without reloading" do
    page.execute_script("window.notReloaded = true")
    find("[data-price-range-target=minRange]").send_keys(:right) # R$100
    expect(min_label).to eq("R$100")

    10.times { find("[data-price-range-target=maxRange]").send_keys(:left) } # R$1.000 down to R$900... 10 stops
    expect(max_label).to eq("R$900")

    expect(page).to have_current_path("/produtos?preco_min=100&preco_max=900")
    expect(names).to contain_exactly("Arcanine", "Charizard")
    expect(page.evaluate_script("window.notReloaded")).to be(true)
  end

  it "never lets the top handle reach the bottom one" do
    19.times { find("[data-price-range-target=maxRange]").send_keys(:left) }

    expect(max_label).to eq("R$100")
    expect(find("[data-price-range-target=maxRange]").value).to eq("1")
  end

  it "takes amounts typed from the cents up, and moves the handles to match" do
    click_button "Valor personalizado"
    de = find("[data-price-range-target=minInput]")

    typed = "3990".chars.map { |digit| de.send_keys(digit); de.value }
    expect(typed).to eq([ "0,03", "0,39", "3,99", "39,90" ])
    expect(min_label).to eq("R$39,90")

    find("[data-price-range-target=maxInput]").send_keys("90000") # 900,00
    expect(max_label).to eq("R$900")
    expect(find("[data-price-range-target=maxRange]").value).to eq("9")
    expect(page).to have_current_path("/produtos?preco_min=39.9&preco_max=900")
    expect(names).to contain_exactly("Pikachu", "Arcanine", "Charizard")
  end

  it "flags a top amount at or below the bottom one, and doesn't apply it" do
    click_button "Valor personalizado"
    find("[data-price-range-target=minInput]").send_keys("50000") # 500,00
    expect(page).to have_current_path("/produtos?preco_min=500")

    find("[data-price-range-target=maxInput]").send_keys("10000") # 100,00
    expect(page).to have_content("O valor máximo deve ser maior que o mínimo.")
    sleep 0.5
    expect(page).to have_current_path("/produtos?preco_min=500")
    expect(names).to contain_exactly("Charizard", "Mew")
  end
end
