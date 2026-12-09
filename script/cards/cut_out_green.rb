# frozen_string_literal: true

# Cuts single cards out of photos taken on a green background, without any AI
# model: colour and geometry only.
#
#   bundle exec ruby script/cards/cut_out_green.rb PHOTOS_DIR [REVIEW_DIR]
#
# For every .jpg under PHOTOS_DIR (recursively), writes next to it, in
# bg-removed/:
#   <name>.png          the card straightened to 63x88 mm, rounded corners,
#                       transparent outside
#   <name>.preview.jpg  the same on white, 900 px, for a quick look
# With REVIEW_DIR, also writes there the original with the cut drawn in
# magenta (whole card, and the four corners at full resolution): check the
# line sits on the card's edge before using a result.
#
# How:
#   1. Background = the "green proportion" (G - max(R, B)) / G, thresholded by
#      Otsu per photo. A proportion, not a difference, so the card's own shadow
#      on the green still counts as background — an absolute difference left
#      ~1% of green under every card.
#   2. Only background connected to the photo's border is removed (flood fill),
#      so green artwork inside the card is never touched.
#   3. A line is fitted to each side (middle 76% of it, outliers trimmed) and
#      the corners are where the lines cross.
#   4. Perspective warp to the real card ratio, cut INSET px inside the
#      detected edge (green light reflects on the card's edge), then the real
#      corner radius (3 mm) as alpha.
#
# Photo rule: the card must not touch the photo's edge — green all around it.
require "vips"
require "fileutils"

module CutOutGreen
  RATIO = 88.0 / 63.0     # card height / width
  CORNER = 3.0 / 63.0     # corner radius, fraction of the width
  INSET = 4.0             # px cut inside the detected edge, full resolution
  SCALE = 0.5             # resolution the edges are found at
  SIDE_TRIM = 0.12        # ignore this much of each side's ends (rounded corners)
  RATIO_RANGE = (1.33..1.47) # measured ratio outside this: detection failed

  module_function

  def green_proportion(image)
    r, g, b = image.bandsplit.map { it.cast(:float) }
    proportion = (g - (r > b).ifthenelse(r, b)) / (g + 1) * 255
    proportion = (proportion > 255).ifthenelse(255, proportion)
    (proportion < 0).ifthenelse(0, proportion)
  end

  def otsu(image)
    histogram = image.cast(:uchar).hist_find.write_to_memory.unpack("L*")
    total = histogram.sum
    sum = histogram.each_with_index.sum { |count, value| count * value }
    best_variance, threshold = 0, 0
    weight_below = sum_below = 0
    histogram.each_with_index do |count, value|
      weight_below += count
      next if weight_below.zero?
      weight_above = total - weight_below
      break if weight_above.zero?
      sum_below += count * value
      mean_below = sum_below.to_f / weight_below
      mean_above = (sum - sum_below).to_f / weight_above
      variance = weight_below * weight_above * (mean_below - mean_above)**2
      best_variance, threshold = variance, value if variance > best_variance
    end
    threshold
  end

  # The card as a mask: everything not reachable from the border through green.
  def card_mask(small)
    proportion = green_proportion(small.gaussblur(1.0))
    threshold = otsu(proportion)
    background = (proportion > threshold).ifthenelse(255, 0).cast(:uchar).rank(5, 5, 12)
    padded = background.embed(1, 1, background.width + 2, background.height + 2, extend: :white)
    padded = padded.draw_flood(128, 0, 0, equal: true)
    card = (padded != 128).ifthenelse(255, 0).cast(:uchar).crop(1, 1, background.width, background.height)
    [ card.rank(9, 9, 40), threshold ]
  end

  # For each row (left/right) or column (top/bottom), the first card pixel.
  def edge_positions(mask)
    w, h = mask.width, mask.height
    read = ->(profile) { profile.cast(:int).write_to_memory.unpack("l*") }
    _, left = mask.profile
    _, right = mask.fliphor.profile
    top, = mask.profile
    bottom, = mask.flipver.profile
    {
      left: read[left], right: read[right].map { w - 1 - it },
      top: read[top], bottom: read[bottom].map { h - 1 - it },
      width: w, height: h
    }
  end

  # Least squares fit of value = a * index + b, twice, dropping the worst 20%
  # of points in between.
  def fit_line(points)
    line = nil
    2.times do
      n = points.size.to_f
      si = points.sum { it[0] }
      sv = points.sum { it[1] }
      sii = points.sum { it[0]**2 }
      siv = points.sum { it[0] * it[1] }
      a = (n * siv - si * sv) / (n * sii - si**2)
      b = (sv - a * si) / n
      line = [ a, b ]
      residuals = points.map { |i, v| (v - (a * i + b)).abs }
      cut = [ residuals.sort[(residuals.size * 0.8).floor], 1.0 ].max
      points = points.zip(residuals).select { |_, r| r <= cut }.map(&:first)
    end
    line
  end

  def side(values, limit)
    found = values.each_index.select { |i| values[i] >= 0 && values[i] < limit }
    return if found.size < 20
    first, last = found.minmax
    margin = (last - first) * SIDE_TRIM
    middle = found.select { |i| i > first + margin && i < last - margin }
    fit_line(middle.map { |i| [ i.to_f, values[i].to_f ] })
  end

  # vertical: x = a*y + b; horizontal: y = c*x + d
  def intersect((a, b), (c, d))
    x = (a * d + b) / (1 - a * c)
    [ x, c * x + d ]
  end

  def solve(matrix, rhs)
    n = rhs.size
    m = matrix.each_with_index.map { |row, i| row.map(&:to_f) + [ rhs[i].to_f ] }
    n.times do |i|
      pivot = (i...n).max_by { |r| m[r][i].abs }
      m[i], m[pivot] = m[pivot], m[i]
      (i + 1...n).each do |r|
        f = m[r][i] / m[i][i]
        (i..n).each { |c| m[r][c] -= f * m[i][c] }
      end
    end
    x = Array.new(n)
    (n - 1).downto(0) { |i| x[i] = (m[i][n] - (i + 1...n).sum { |c| m[i][c] * x[c] }) / m[i][i] }
    x
  end

  # Maps output (u, v) to photo (x, y).
  def homography(output_corners, photo_corners)
    rows = []
    rhs = []
    output_corners.zip(photo_corners).each do |(u, v), (x, y)|
      rows << [ u, v, 1, 0, 0, 0, -u * x, -v * x ]
      rhs << x
      rows << [ 0, 0, 0, u, v, 1, -u * y, -v * y ]
      rhs << y
    end
    solve(rows, rhs) + [ 1.0 ]
  end

  def load(path)
    photo = Vips::Image.new_from_file(path).autorot
    photo = photo.icc_transform("srgb", embedded: true) if photo.get_typeof("icc-profile-data").nonzero?
    photo = photo.colourspace(:srgb)
    photo.bands > 3 ? photo.extract_band(0, n: 3) : photo
  end

  # Returns [cutout, corners, measured_ratio, threshold], or raises.
  def cut_out(photo)
    mask, threshold = card_mask(photo.resize(SCALE))
    edges = edge_positions(mask)
    lines = {
      left: side(edges[:left], edges[:width]), right: side(edges[:right], edges[:width]),
      top: side(edges[:top], edges[:height]), bottom: side(edges[:bottom], edges[:height])
    }
    raise "card edges not found (does the card touch the photo's edge?)" if lines.values.any?(&:nil?)

    corners = [
      intersect(lines[:left], lines[:top]), intersect(lines[:right], lines[:top]),
      intersect(lines[:right], lines[:bottom]), intersect(lines[:left], lines[:bottom])
    ].map { |x, y| [ x / SCALE, y / SCALE ] }

    distance = ->(p, q) { Math.hypot(p[0] - q[0], p[1] - q[1]) }
    width = (distance[corners[0], corners[1]] + distance[corners[3], corners[2]]) / 2
    height = (distance[corners[0], corners[3]] + distance[corners[1], corners[2]]) / 2
    ratio = height / width
    raise format("not card-shaped (measured ratio %.3f)", ratio) unless RATIO_RANGE.cover?(ratio)

    out_w = width.round
    out_h = (out_w * RATIO).round
    k = INSET
    h = homography([ [ -k, -k ], [ out_w - 1 + k, -k ], [ out_w - 1 + k, out_h - 1 + k ], [ -k, out_h - 1 + k ] ], corners)
    xy = Vips::Image.xyz(out_w, out_h)
    u = xy.extract_band(0).cast(:double)
    v = xy.extract_band(1).cast(:double)
    den = u * h[6] + v * h[7] + 1
    map = ((u * h[0] + v * h[1] + h[2]) / den).bandjoin((u * h[3] + v * h[4] + h[5]) / den)
    card = photo.mapim(map, interpolate: Vips::Interpolate.new(:bicubic)).cast(:uchar)

    radius = (CORNER * out_w).round
    svg = %(<svg xmlns="http://www.w3.org/2000/svg" width="#{out_w}" height="#{out_h}">) +
          %(<rect width="#{out_w}" height="#{out_h}" rx="#{radius}" ry="#{radius}" fill="#fff"/></svg>)
    alpha = Vips::Image.svgload_buffer(svg).extract_band(3)
    [ card.bandjoin(alpha), corners, ratio, threshold ]
  end

  def draw_cut(image, corners, dx, dy)
    4.times do |i|
      a = corners[i]
      b = corners[(i + 1) % 4]
      image = image.draw_line([ 255, 0, 255 ], a[0] - dx, a[1] - dy, b[0] - dx, b[1] - dy)
    end
    image
  end

  def write_review(photo, cutout, corners, dir, name)
    xs = corners.map(&:first)
    ys = corners.map(&:last)
    x0 = [ xs.min - 60, 0 ].max.floor
    y0 = [ ys.min - 60, 0 ].max.floor
    crop = photo.crop(x0, y0, [ xs.max + 60, photo.width ].min.ceil - x0, [ ys.max + 60, photo.height ].min.ceil - y0)
    crop = draw_cut(crop, corners, x0, y0)
    on_magenta = cutout.flatten(background: [ 255, 0, 255 ])
    crop.resize(900.0 / crop.height).cast(:uchar)
        .join(on_magenta.resize(900.0 / on_magenta.height).cast(:uchar), :horizontal, shim: 10, background: [ 0, 0, 0 ])
        .jpegsave(File.join(dir, "#{name}.jpg"), Q: 85)

    zooms = corners.map do |x, y|
      zx = (x - 150).clamp(0, photo.width - 300).round
      zy = (y - 150).clamp(0, photo.height - 300).round
      draw_cut(photo.crop(zx, zy, 300, 300), corners, zx, zy)
    end
    Vips::Image.arrayjoin(zooms, across: 4, shim: 6).jpegsave(File.join(dir, "#{name}.corners.jpg"), Q: 85)
  end

  def run(photos_dir, review_dir = nil)
    FileUtils.mkdir_p(review_dir) if review_dir
    paths = Dir.glob(File.join(photos_dir, "**", "*.{jpg,jpeg,JPG,JPEG}")).reject { it.include?("/bg-removed/") }.sort
    abort "no .jpg photos under #{photos_dir}" if paths.empty?

    paths.each do |path|
      relative = path.delete_prefix(photos_dir).delete_prefix("/")
      photo = load(path)
      cutout, corners, ratio, threshold = cut_out(photo)
      out_dir = File.join(File.dirname(path), "bg-removed")
      FileUtils.mkdir_p(out_dir)
      base = File.basename(path, ".*")
      cutout.pngsave(File.join(out_dir, "#{base}.png"), keep: :none)
      cutout.flatten(background: [ 255, 255, 255 ]).thumbnail_image(900).jpegsave(File.join(out_dir, "#{base}.preview.jpg"), Q: 88)
      write_review(photo, cutout, corners, review_dir, relative.tr("/", "_").sub(/\.\w+\z/, "")) if review_dir
      puts format("%-40s %dx%d  ratio %.3f  threshold %d", relative, cutout.width, cutout.height, ratio, threshold)
    rescue => e
      warn "#{relative}: skipped — #{e.message}"
    end
  end
end

if $PROGRAM_NAME == __FILE__
  abort "usage: bundle exec ruby #{$PROGRAM_NAME} PHOTOS_DIR [REVIEW_DIR]" if ARGV.empty?
  CutOutGreen.run(File.expand_path(ARGV[0]), ARGV[1] && File.expand_path(ARGV[1]))
end
