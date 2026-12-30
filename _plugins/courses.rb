# frozen_string_literal: true

# Turns every folder in courses/<semester>/<course>/ into a web page, using the
# one shared design in _layouts/course.html.
#
# It also checks the content. If anything is wrong the build stops and lists
# every problem by file and row, so a mistake never reaches the live website.

require "csv"
require "date"
require "erb"
require "yaml"

module CourseSite
  TERMS = %w[spring summer monsoon winter].freeze # in calendar order

  COURSE_FILES = %w[course.yml index.md staff.yml schedule.csv grading.md resources.md].freeze
  COURSE_KEYS = %w[title code time location image].freeze
  STAFF_KEYS = %w[name role email website office_hours photo].freeze

  SCHEDULE_COLUMNS = %w[lecture date topic slides notes recording reading].freeze
  SCHEDULE_LINKS = %w[slides notes recording reading].freeze
  EXTERNAL_COLUMNS = %w[semester code title instructors url].freeze

  class Page < Jekyll::PageWithoutAFile
    def initialize(site, dir, data)
      super(site, site.source, dir, "index.html")
      self.data = data
      self.content = ""
    end
  end

  class Generator < Jekyll::Generator
    priority :high

    def generate(site)
      @site = site
      @problems = []
      @offerings = Hash.new { |all, slug| all[slug] = [] }
      @markdown = site.find_converter_instance(Jekyll::Converters::Markdown)

      # Course source files are rendered below; only materials/ is published as-is.
      site.static_files.reject! { |f| source_only?(f.relative_path) }
      site.pages.reject! { |p| p.relative_path.start_with?("courses/") }

      courses = course_folders.filter_map { |semester, slug| build_course(semester, slug) }
      listing = courses + external_courses

      stop_with_problems if @problems.any?

      site.data["catalogue"] = listing.group_by { |c| c["semester"] }
                                      .sort_by { |semester, _| semester_order(semester) }.reverse
                                      .map { |semester, list| { "name" => semester_name(semester), "courses" => list.sort_by { |c| c["title"].downcase } } }
    end

    private

    # ---- Finding courses ----

    def course_folders
      root = File.join(@site.source, "courses")
      return [] unless Dir.exist?(root)

      entries(root).flat_map do |semester|
        path = File.join(root, semester)
        unless File.directory?(path)
          problem("courses/#{semester}", "files can't sit directly in courses/. Put them inside a course folder.")
          next []
        end
        unless valid_semester?(semester)
          problem("courses/#{semester}", "semester folders must look like monsoon-2027 or spring-2028.")
          next []
        end
        entries(path).filter_map do |slug|
          label = "courses/#{semester}/#{slug}"
          if !File.directory?(File.join(path, slug))
            problem(label, "files can't sit directly in a semester folder. Put them inside a course folder.")
          elsif slug !~ /\A[a-z0-9]+(-[a-z0-9]+)*\z/
            problem(label, "course folder names may only use lowercase letters, numbers and hyphens, like machine-learning.")
          else
            next [semester, slug]
          end
          nil
        end
      end
    end

    def build_course(semester, slug)
      @folder = "courses/#{semester}/#{slug}"
      check_folder_contents

      info = read_yaml("course.yml", required: true)
      info = check_hash("course.yml", info, COURSE_KEYS, required: %w[title]) || {}
      COURSE_KEYS.each do |key|
        next unless info[key].is_a?(Array) || info[key].is_a?(Hash)

        problem(path("course.yml"), "\"#{key}\" must be plain text on one line.")
        info[key] = nil
      end

      info["image"] = link_to("course.yml", info["image"], "image")
      staff = read_staff
      instructors = staff.select { |person| person["role"].to_s.match?(/instructor|professor/i) }
      lectures = read_csv("schedule.csv", SCHEDULE_COLUMNS, %w[topic], %w[date], SCHEDULE_LINKS)

      data = info.merge(
        "layout" => "course",
        "course_url" => course_url,
        "semester_name" => semester_name(semester),
        "overview" => read_markdown("index.md"),
        "staff" => staff,
        "lectures" => lectures,
        "has_dates" => lectures.any? { |row| row["date"] },
        "link_columns" => SCHEDULE_LINKS.select { |column| lectures.any? { |row| row[column] } },
        "grading" => read_markdown("grading.md"),
        "resources" => read_markdown("resources.md")
      )
      data["math"] = data.to_s.include?("\\(") || data.to_s.include?("\\[")

      # Every semester of the same course shares one list, so their pages link to each other.
      data["offerings"] = @offerings[slug]
      @offerings[slug] << { "name" => semester_name(semester), "url" => course_url, "order" => semester_order(semester) }
      @offerings[slug].sort_by! { |offering| offering["order"] }

      @site.pages << Page.new(@site, "#{semester}/#{slug}", data)

      names = instructors.map { |person| person["name"] }.join(", ")
      { "semester" => semester, "code" => info["code"], "title" => info["title"].to_s,
        "image" => info["image"],
        "instructors" => names.empty? ? nil : names, "url" => course_url }
    end

    def check_folder_contents
      entries(File.join(@site.source, @folder)).each do |name|
        next if name == "materials" || COURSE_FILES.include?(name)

        problem(path(name), "not a recognised course file. Allowed: #{COURSE_FILES.join(', ')}. " \
                            "Put slides, PDFs and images in materials/.")
      end
    end

    def external_courses
      @folder = nil
      read_csv("external-courses.csv", EXTERNAL_COLUMNS, %w[semester title url], [], %w[url]).filter_map do |row|
        semester = row["semester"].to_s
        next if semester.empty? # already reported

        unless valid_semester?(semester)
          problem("external-courses.csv", "\"#{semester}\" must look like monsoon-2025.")
          next
        end
        row.merge("title" => row["title"].to_s)
      end
    end

    # ---- Reading files ----

    def read_text(file)
      full = File.join(@site.source, path(file))
      return nil unless File.file?(full)

      text = File.binread(full).force_encoding("UTF-8").delete_prefix("\uFEFF")
      return text if text.valid_encoding?

      problem(path(file), "contains characters saved in an old format. In Excel, save as \"CSV UTF-8\".")
      nil
    end

    def read_markdown(file)
      text = read_text(file)
      return nil if text.nil?

      text = text.sub(/\A---\s*\n.*?\n---\s*\n/m, "")
      text.strip.empty? ? nil : to_html(text)
    end

    def read_yaml(file, required: false)
      unless File.file?(File.join(@site.source, path(file)))
        problem(path(file), "is missing. Every course needs this file.") if required
        return nil
      end
      text = read_text(file)
      text && YAML.safe_load(text, permitted_classes: [Date, Time])
    rescue Psych::Exception => e
      where = e.respond_to?(:line) && e.line ? "near line #{e.line}: " : ""
      problem(path(file), "#{where}can't be read. Check the spacing, and put quotes around any text containing a colon (:).")
      nil
    end

    def read_staff
      check_list("staff.yml", read_yaml("staff.yml"), "the file").filter_map do |person|
        item = check_hash("staff.yml", person, STAFF_KEYS, required: %w[name])
        next unless item

        %w[website photo].each { |key| item[key] = link_to("staff.yml", item[key], key) }
        item
      end
    end

    def read_csv(file, columns, required, dates, links)
      text = read_text(file)
      return [] if text.nil? || text.strip.empty?

      header, *rows = CSV.parse(text)
      header = (header || []).map { |h| h.to_s.strip.downcase }
      unknown = header.reject(&:empty?) - columns
      missing = required - header
      problem(path(file), "unknown column #{unknown.map(&:inspect).join(', ')}. Allowed: #{columns.join(', ')}.") if unknown.any?
      problem(path(file), "the first row must include the column #{missing.map(&:inspect).join(', ')}.") if missing.any?
      return [] if unknown.any? || missing.any?

      rows.each_with_index.filter_map do |cells, index|
        cells = cells.map { |c| c.to_s.strip }
        next if cells.all?(&:empty?)

        where = "row #{index + 2}"
        if cells.drop(header.size).any? { |c| !c.empty? }
          problem(path(file), "#{where} has too many columns. Put quotes around any text containing a comma.")
          next
        end
        row = header.zip(cells).to_h.reject { |key, value| key.empty? || value.to_s.empty? }
        (required - row.keys).each { |key| problem(path(file), "#{where} has no #{key}.") }
        dates.each { |key| row[key] = date(file, where, key, row[key]) if row[key] }
        links.each { |key| row[key] = link_to(file, row[key], "#{where}, #{key}") if row[key] }
        row["lecture"] = row["lecture"].gsub(/\s*-\s*/, "–") if row["lecture"] # 2-3 becomes 2–3
        row["exam"] = true if !row["lecture"] && row["topic"].to_s.match?(/\b(exam|midterm|final|quiz)/i)
        row
      end
    rescue CSV::MalformedCSVError => e
      problem(path(file), "can't be read near row #{e.line_number}. Look for a missing or extra quote mark (\").")
      []
    end

    # Links to materials/ are made absolute, matching the links in the schedule.
    def to_html(text)
      @markdown.convert(text).gsub(%r{(href|src)="(?:\./)?materials/}) { "#{Regexp.last_match(1)}=\"#{course_url}materials/" }
    end

    # ---- Checking values ----

    def check_hash(file, value, keys, required:)
      unless value.is_a?(Hash)
        problem(path(file), "isn't laid out as expected. Compare it with the one in _starter-course/.") unless value.nil?
        return nil
      end
      unknown = value.keys.map(&:to_s) - keys
      problem(path(file), "unknown field #{unknown.map(&:inspect).join(', ')}. Allowed: #{keys.join(', ')}.") if unknown.any?
      required.each { |key| problem(path(file), "\"#{key}\" is missing.") if value[key].to_s.strip.empty? }
      value.dup
    end

    def check_list(file, value, name)
      return [] if value.nil?
      return value if value.is_a?(Array)

      problem(path(file), "#{name} must be a list, with each entry starting with a dash (-).")
      []
    end

    def date(file, where, key, value)
      raise ArgumentError unless value.match?(/\A\d{4}-\d{2}-\d{2}\z/)

      Date.strptime(value, "%Y-%m-%d").strftime("%a %-d %b")
    rescue ArgumentError
      problem(path(file), "#{where}, #{key}: \"#{value}\" isn't a valid date. Write it as YYYY-MM-DD, like 2027-08-23.")
      nil
    end

    # Accepts a full web address, or the name of a file in the course's materials/.
    def link_to(file, value, where)
      value = value.to_s.strip
      return nil if value.empty?
      return value if value.match?(%r{\Ahttps?://\S+\z}i)

      if @folder.nil?
        problem(path(file), "#{where}: \"#{value}\" must be a full web address starting with https://.")
        return nil
      end
      name = value.delete_prefix("materials/")
      return "#{course_url}materials/#{name.split('/').map { |part| ERB::Util.url_encode(part) }.join('/')}" if material?(name)

      problem(path(file), "#{where}: \"#{value}\" isn't in #{@folder}/materials/. " \
                          "Check the spelling and capital letters, or use a full https:// link.")
      nil
    end

    # Compares exact names, because Macs ignore capital letters but web servers don't.
    def material?(name)
      dir = File.join(@site.source, @folder, "materials")
      name.split("/").each do |part|
        return false unless File.directory?(dir) && entries(dir).include?(part)

        dir = File.join(dir, part)
      end
      File.file?(dir)
    end

    # ---- Small helpers ----

    def source_only?(relative_path)
      file = relative_path.delete_prefix("/")
      file == "external-courses.csv" || (file.start_with?("courses/") && file !~ %r{\Acourses/[^/]+/[^/]+/materials/})
    end

    def entries(dir)
      Dir.children(dir).reject { |name| name.start_with?(".", "~$") }.sort
    end

    def course_url
      "#{@site.config['baseurl']}/#{@folder.delete_prefix('courses/')}/"
    end

    def path(file)
      @folder ? "#{@folder}/#{file}" : file
    end

    def valid_semester?(name)
      name.match?(/\A(#{TERMS.join('|')})-\d{4}\z/)
    end

    def semester_name(semester)
      semester.split("-").map(&:capitalize).join(" ")
    end

    def semester_order(semester)
      term, year = semester.split("-")
      [year.to_i, TERMS.index(term)]
    end

    def problem(file, message)
      @problems << "#{file}: #{message}"
      nil
    end

    def stop_with_problems
      warn "\nThe website was not built. Please fix:\n\n"
      @problems.uniq.each { |p| warn "  - #{p}" }
      warn "\nSee AGENTS.md for help.\n\n"

      # During a live preview, keep running so the page updates once it's fixed.
      raise Jekyll::Errors::FatalException, "Fix the problems listed above." if @site.config["watch"]

      $stdout.flush
      exit!(1) # stop at once, so Jekyll doesn't bury the list under a stack trace
    end
  end

  # Publish courses/<semester>/<course>/materials/x at /<semester>/<course>/materials/x
  Jekyll::Hooks.register :site, :post_read do |site|
    site.static_files.map! do |file|
      match = file.relative_path.match(%r{\A/?courses/([^/]+/[^/]+/materials(?:/.*)?)/[^/]+\z})
      match ? Material.new(site, file, match[1]) : file
    end
  end

  class Material < Jekyll::StaticFile
    def initialize(site, file, public_dir)
      super(site, site.source, File.dirname(file.relative_path), file.name)
      @public_dir = public_dir
    end

    def destination_rel_dir
      @public_dir
    end

    def url
      "/#{@public_dir}/#{name}"
    end
  end
end
