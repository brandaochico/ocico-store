# frozen_string_literal: true

# Banners with both images attached, from small transparent PNGs in
# spec/fixtures/files. Require it where needed, like melhor_envio_api.rb.
module Banners
  module_function

  def image(name = "banner_desktop.png")
    Rack::Test::UploadedFile.new(Rails.root.join("spec/fixtures/files", name), "image/png")
  end

  def create(**attributes)
    Banner.create!(
      name: "Banner",
      desktop_image: image("banner_desktop.png"),
      mobile_image: image("banner_mobile.png"),
      **attributes
    )
  end
end
