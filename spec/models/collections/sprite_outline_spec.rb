# frozen_string_literal: true

require "rails_helper"

RSpec.describe Collections::SpriteOutline do
  # 3x3, transparent but for a red pixel in the middle.
  let(:dot) do
    pixels = Array.new(3) { |y| Array.new(3) { |x| x == 1 && y == 1 ? [ 255, 0, 0, 255 ] : [ 0, 0, 0, 0 ] } }
    Vips::Image.new_from_memory(pixels.flatten.pack("C*"), 3, 3, 4, :uchar).copy(interpretation: :srgb)
  end

  def pixels(png)
    image = Vips::Image.new_from_buffer(png, "")
    Array.new(image.height) { |y| Array.new(image.width) { |x| image.getpoint(x, y).map(&:to_i) } }
  end

  it "rings the silhouette in white, diagonals included, growing the canvas by the outline" do
    out = pixels(described_class.call(dot.write_to_buffer(".png")))

    expect(out.size).to eq(5)
    expect(out[2][2]).to eq([ 255, 0, 0, 255 ])
    [ [ 1, 1 ], [ 1, 2 ], [ 1, 3 ], [ 2, 1 ], [ 2, 3 ], [ 3, 1 ], [ 3, 2 ], [ 3, 3 ] ].each do |y, x|
      expect(out[y][x]).to eq([ 255, 255, 255, 255 ])
    end
    expect(out[0][0][3]).to eq(0)
    expect(out[0][2][3]).to eq(0)
  end

  it "gives an image without transparency an outline around its whole rectangle" do
    out = pixels(described_class.call(dot.extract_band(0, n: 3).write_to_buffer(".png")))

    expect(out[0][0]).to eq([ 255, 255, 255, 255 ])
    expect(out[2][2]).to eq([ 255, 0, 0, 255 ])
  end

  it "raises for bytes that aren't an image" do
    expect { described_class.call("not an image") }.to raise_error(Vips::Error)
  end
end
