# frozen_string_literal: true

module OcicoAdmin
  # solidus_admin's "contact" address fieldset — what its order and customer
  # address forms render — plus CPF/CNPJ first, street number after the street and
  # neighbourhood after the complement (app/overrides/brazilian_address.rb).
  # Registered in place of "ui/forms/address/fieldsets/contact" in
  # config/initializers/solidus_admin.rb. Only the field list is extended, so
  # the stock fields, their layout and the country/state switching stay
  # upstream's. Stock locations use the "location" fieldset and have no such
  # columns.
  class ContactAddressFieldsetComponent < SolidusAdmin::UI::Forms::Address::Fieldsets::Contact::Component
    INSERTED_AFTER = { street: :street_number, street_contd: :neighborhood }.freeze

    def fields_map
      super.each_with_object({ tax_document: -> { text_field_component(:tax_document) } }) do |(name, field), fields|
        fields[name] = field
        added = INSERTED_AFTER[name]
        fields[added] = -> { text_field_component(added) } if added
      end
    end
  end
end
