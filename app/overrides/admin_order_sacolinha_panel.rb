# frozen_string_literal: true

# The Sacolinha on an order's admin page (spree/admin/orders/edit — where
# solidus_admin's order list opens an order, since solidus_admin 0.5 has no
# shipments screen of its own): a held purchase says not to ship it and what
# became of each item; a dispatch lists the held items to pack, from which
# orders. See app/models/sacolinha.rb.
module AdminOrderSacolinhaPanel
  Deface::Override.new(
    virtual_path: "spree/admin/orders/edit",
    name: "admin_order_sacolinha_panel",
    insert_top: "[data-hook='admin_order_edit_sub_header']",
    partial: "spree/admin/orders/sacolinha_panel"
  )
end
