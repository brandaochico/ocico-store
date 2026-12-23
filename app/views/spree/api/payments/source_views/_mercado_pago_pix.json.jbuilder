# frozen_string_literal: true

# Every order in the API renders its payments' sources through one of these,
# and the admin's order page loads its shipments (the "Ship" button) from
# there. Without the payer's document: the API also answers customers.
json.call(payment_source, :id, :mp_order_id, :expires_at)
