# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

# The home page's rows of cards (home/_collection, row_pager_controller.js):
# paged with arrows on a desktop, not circular. Phones scroll them with a
# finger and get no arrows (CSS below md), which isn't driven here.
RSpec.describe "Home page rows", type: :system, js: true do
  let!(:store) { create(:store) }
  let(:tipo) { create(:taxonomy, name: "Tipo") }
  let!(:singles) { create(:taxon, name: "Cartas Avulsas", taxonomy: tipo, parent: tipo.root) }

  before do
    page.driver.browser.manage.window.resize_to(1440, 900)
    10.times { |i| create(:product, name: "Carta #{i}", available_on: (i + 1).days.ago).tap { it.taxons << singles } }
  end

  def row = find("[data-controller='row-pager']", match: :first)
  def track = row.find("ul")
  def previous_arrow = "[data-row-pager-target=previous]"
  def next_arrow = "[data-row-pager-target=next]"

  # The row scrolls smoothly: what's in view settles a moment after a click.
  def settled_on(names)
    deadline = Time.current + Capybara.default_max_wait_time
    sleep 0.1 until fully_visible == names || Time.current > deadline
    fully_visible
  end

  def fully_visible
    track.evaluate_script(<<~JS)
      [...this.children].filter(li => {
        const r = li.getBoundingClientRect(), u = this.getBoundingClientRect()
        return r.left >= u.left - 1 && r.right <= u.right + 1
      }).map(li => li.querySelector("[itemprop=name]").innerText)
    JS
  end

  it "pages four cards at a time, hiding each arrow at its end" do
    visit root_path

    expect(fully_visible).to eq((0..3).map { "Carta #{it}" })
    expect(row).to have_no_css(previous_arrow)

    row.find(next_arrow).click
    expect(row).to have_css(previous_arrow)
    expect(settled_on((4..7).map { "Carta #{it}" })).to eq((4..7).map { "Carta #{it}" })

    row.find(next_arrow).click
    expect(row).to have_no_css(next_arrow)
    expect(settled_on((6..9).map { "Carta #{it}" })).to eq((6..9).map { "Carta #{it}" })

    row.find(previous_arrow).click
    expect(row).to have_css(next_arrow)
  end

  it "shows no arrows when every card fits" do
    Spree::Product.where.not(name: (0..2).map { "Carta #{it}" }).destroy_all
    visit root_path

    expect(row).to have_no_css(previous_arrow)
    expect(row).to have_no_css(next_arrow)
  end
end
