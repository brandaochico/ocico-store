# frozen_string_literal: true

require "solidus_starter_frontend_spec_helper"

RSpec.describe OcicoAdmin::ContactAddressFieldsetComponent, type: :component do
  it "is the fieldset solidus_admin's order and customer address forms render" do
    expect(SolidusAdmin::Config.components["ui/forms/address/fieldsets/contact"]).to eq(described_class)
  end

  it "adds CPF/CNPJ, street number and neighbourhood to the stock fields, in Brazilian address order" do
    render_inline(SolidusAdmin::Config.components["ui/forms/address"].new(
      addressable: build(:address), form_field_name: "order[bill_address_attributes]"
    ))

    names = page.all("input[name^='order[bill_address_attributes]']").map { _1[:name][/\[(\w+)\]\z/, 1] }
    expect(names).to include("address1", "street_number", "address2", "neighborhood", "zipcode", "phone")
    expect(names.first).to eq("tax_document")
    expect(names.index("street_number")).to eq(names.index("address1") + 1)
    expect(names.index("neighborhood")).to eq(names.index("address2") + 1)
  end
end
