# Out of office: turns on the "office closed" banner and disables the online
# booking buttons while today (French time) is inside a closure period.
#
# The periods are NOT stored in the repository. They come from the
# OUT_OF_OFFICE environment variable, set from a GitHub Actions variable by the
# deploy workflow (see MAINTAINERS.md). One period per line:
#
#   2026-12-24 2027-01-04
#
# = first and last closed day, both included. Lines starting with "#" are
# ignored. The site is rebuilt every night just after midnight French time,
# so the banner appears and disappears on the right day.
#
# Local preview: OUT_OF_OFFICE_TODAY=YYYY-MM-DD pretends today is that date.
require "date"

module OutOfOffice
  DATE = /\A\d{4}-\d{2}-\d{2}\z/

  module_function

  # Today's date in France (Europe/Paris): UTC+1 in winter, UTC+2 from the
  # last Sunday of March to the last Sunday of October (01:00 UTC).
  def paris_today(now = Time.now.utc)
    y = now.year
    summer_start = Time.utc(y, 3, last_sunday(y, 3).day, 1)
    summer_end = Time.utc(y, 10, last_sunday(y, 10).day, 1)
    offset = now >= summer_start && now < summer_end ? 2 : 1
    (now + offset * 3600).to_date
  end

  def last_sunday(year, month)
    d = Date.new(year, month, -1)
    d - d.wday
  end

  # Empty or missing value = no periods. Error messages give the line number
  # only, never the dates themselves.
  def parse(raw)
    periods = []
    raw.to_s.split(/[\n;]/).each_with_index do |line, i|
      text = line.strip
      next if text.empty? || text.start_with?("#")

      parts = text.split(/\s+|\.\./).reject(&:empty?)
      unless parts.size == 2 && parts.all? { |p| p.match?(DATE) }
        raise Jekyll::Errors::FatalException,
              "OUT_OF_OFFICE, line #{i + 1}: expected \"YYYY-MM-DD YYYY-MM-DD\" (first and last closed day)"
      end

      begin
        from, to = parts.map { |p| Date.iso8601(p) }
      rescue Date::Error
        raise Jekyll::Errors::FatalException, "OUT_OF_OFFICE, line #{i + 1}: not a real date"
      end
      if from > to
        raise Jekyll::Errors::FatalException, "OUT_OF_OFFICE, line #{i + 1}: the first day is after the last day"
      end

      periods << [from, to]
    end
    merge(periods)
  end

  # Joins overlapping or back-to-back periods, so the reopening date is the
  # real one (e.g. 20-31 Dec + 1-4 Jan reopens on 5 Jan).
  def merge(periods)
    periods.sort.each_with_object([]) do |(from, to), out|
      if out.any? && from <= out.last[1] + 1
        out.last[1] = [out.last[1], to].max
      else
        out << [from, to]
      end
    end
  end

  def format_date(date, t, long: false)
    day = date.day == 1 && t["first_day"] ? t["first_day"] : date.day.to_s
    template = long ? t["date_long"] : t["date"]
    format(template, d: day, month: t["months"][date.month - 1],
                     year: date.year, weekday: t["weekdays"][date.wday])
  end
end

module Jekyll
  class OutOfOfficeGenerator < Generator
    safe true
    priority :highest

    def generate(site)
      periods = OutOfOffice.parse(ENV["OUT_OF_OFFICE"])
      today = if ENV["OUT_OF_OFFICE_TODAY"].to_s.empty?
                OutOfOffice.paris_today
              else
                Date.iso8601(ENV["OUT_OF_OFFICE_TODAY"])
              end

      from, to = periods.find { |f, l| today >= f && today <= l }
      unless from
        site.data["out_of_office"] = nil
        Jekyll.logger.info "Out of office:", "not active today"
        return
      end

      reopen = to + 1
      info = { "reopen" => reopen.iso8601 }
      site.data["i18n"].each do |lang, strings|
        t = strings["out_of_office"]
        next unless t

        info[lang] = {
          "banner" => format(t["banner"], from: OutOfOffice.format_date(from, t),
                                          to: OutOfOffice.format_date(to, t)),
          "booking" => format(t["booking"], reopen: OutOfOffice.format_date(reopen, t, long: true)),
        }
      end
      site.data["out_of_office"] = info
      Jekyll.logger.info "Out of office:", "active today (banner on, online booking off)"
    end
  end
end
