# frozen_string_literal: true

# The recipient's CPF/CNPJ in the summary beside every tab of an order's admin
# page: the shipping label can't be bought without it, and the page the order
# list opens (Shipments) shows no address.
module AdminOrderTaxDocument
  Deface::Override.new(
    virtual_path: "spree/admin/shared/_order_summary",
    name: "admin_order_tax_document",
    insert_bottom: "#order_tab_summary dl",
    partial: "spree/admin/orders/tax_document"
  )
end
