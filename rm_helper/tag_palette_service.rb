# encoding: UTF-8

module ULOL
  module RMHelper
    class TagPaletteService
      DEFAULTS_SECTION = 'ULOL.RMHelper'.freeze
      MAPPINGS_KEY = 'tag_palette_mappings'.freeze
      LAST_GROUP_KEY = 'last_group'.freeze
      RM_SUFFIX = ' RM'.freeze

      def initialize(catalog, material_service)
        @catalog = catalog
        @material_service = material_service
      end

      def payload
        groups = @catalog.payload[:groups]
        mappings = saved_mappings
        rows = group_rows(collect_rows)

        rows.each do |row|
          row[:matches] = groups.each_with_object({}) do |group, memo|
            match = match_for(row, group[:name], group[:entries], mappings)
            memo[group[:name]] = match if match
          end
        end

        {
          ok: true,
          groups: groups,
          rows: rows,
          last_group: last_group
        }
      rescue StandardError => e
        { ok: false, message: e.message, groups: groups || [], rows: [] }
      end

      def apply_assignments(payload)
        group_name = payload['palette_group'].to_s
        assignments = Array(payload['assignments'])
        return { ok: false, message: '적용할 매칭이 없습니다.' } if assignments.empty?

        model = Sketchup.active_model
        model.start_operation('Apply RM Palette by Tag', true)
        applied = 0
        skipped = 0
        faces = 0
        total = assignments.sum { |assignment| Array(assignment['entity_ids'] || assignment['entity_id']).uniq.length }
        completed = 0
        mappings = saved_mappings
        mappings[group_name] ||= {}

        assignments.each do |assignment|
          entry_name = assignment['entry_name'].to_s
          mapping_key = assignment['mapping_key'].to_s
          entity_ids = Array(assignment['entity_ids'] || assignment['entity_id']).uniq
          succeeded = false

          entity_ids.each do |entity_id|
            entity = find_entity(entity_id)
            if !entity_valid?(entity) || entry_name.empty?
              skipped += 1
            else
              result = @material_service.apply_to_entities(group_name, entry_name, [entity], operation_name: nil)
              if result[:ok]
                applied += 1
                faces += result[:face_count].to_i
                succeeded = true
              else
                skipped += 1
              end
            end
            completed += 1
            yield(completed, total) if block_given?
          end
          mappings[group_name][mapping_key] = entry_name if succeeded && !mapping_key.empty?
        end

        model.commit_operation
        save_mappings(mappings)
        {
          ok: true,
          message: "Tag palette 적용 완료: #{applied}개 그룹, #{faces}개 Face, 건너뜀 #{skipped}개"
        }
      rescue StandardError => e
        Sketchup.active_model&.abort_operation rescue nil
        { ok: false, message: e.message }
      end

      def reset_mappings(payload)
        group_name = payload['palette_group'].to_s
        return { ok: false, message: 'Select a palette first.' } if group_name.empty?

        mappings = saved_mappings
        mappings.delete(group_name)
        save_mappings(mappings)

        { ok: true, message: 'Matching reset to automatic defaults.' }
      rescue StandardError => e
        { ok: false, message: e.message }
      end

      private

      def collect_rows
        model = Sketchup.active_model
        return [] unless model

        model.selection.to_a.flat_map { |root| collect_root_rows(root) }
      end

      def collect_root_rows(root)
        return [] unless container?(root)

        root_name = entity_name(root)
        floor_groups = child_entities_for(root).select { |entity| container?(entity) && rm_group_name?(entity_name(entity)) }

        floor_groups.flat_map do |floor_group|
          floor_name = strip_rm_suffix(entity_name(floor_group))
          child_entities_for(floor_group).select { |entity| container?(entity) && rm_group_name?(entity_name(entity)) }.map do |minor_group|
            row_for(root_name, floor_name, minor_group)
          end
        end
      end

      def group_rows(rows)
        grouped = {}
        rows.each do |row|
          key = [row[:mapping_key], row[:status], (row[:status] == 'invalid_tag' ? row[:tag_name] : nil)]
          if grouped.key?(key)
            grouped[key][:entity_ids] << row[:entity_id] unless grouped[key][:entity_ids].include?(row[:entity_id])
            grouped[key][:floors] << row[:floor_name] unless grouped[key][:floors].include?(row[:floor_name])
            grouped[key][:legacy_mapping_keys] << row[:legacy_mapping_key]
          else
            grouped[key] = row.merge(
              id: JSON.generate(key),
              entity_ids: [row[:entity_id]],
              floors: [row[:floor_name]],
              legacy_mapping_keys: [row[:legacy_mapping_key]]
            )
            grouped[key].delete(:entity_id)
            grouped[key].delete(:floor_name)
            grouped[key].delete(:legacy_mapping_key)
          end
        end

        grouped.values.each do |row|
          row[:floors] = row[:floors].map { |floor| floor_label(floor) }.uniq.sort_by { |floor| floor_sort_key(floor) }
          row[:legacy_mapping_keys].uniq!
        end
      end

      def floor_label(name)
        floor = name.to_s.strip
        return "F#{Regexp.last_match(1).to_i}" if floor =~ /\A(\d+)F\z/i
        return "F#{Regexp.last_match(1).to_i}" if floor =~ /\AF(\d+)\z/i
        return "B#{Regexp.last_match(1).to_i}" if floor =~ /\AB(\d+)\z/i

        floor
      end

      def floor_sort_key(name)
        label = floor_label(name)
        return [0, Regexp.last_match(1).to_i] if label =~ /\AF(\d+)\z/i
        return [1, Regexp.last_match(1).to_i] if label =~ /\AB(\d+)\z/i

        [2, label]
      end

      def row_for(root_name, floor_name, minor_group)
        minor_group_name = entity_name(minor_group)
        raw_minor_name = strip_rm_suffix(minor_group_name)
        minor_name = remove_floor_prefix(raw_minor_name, floor_name)
        tag_name = tag_name_for(minor_group)
        parsed = parse_tag(tag_name)
        rm_candidate = rm_tag?(parsed)
        status = status_for(tag_name, parsed, rm_candidate)

        {
          id: entity_key(minor_group),
          entity_id: entity_key(minor_group),
          root_name: root_name,
          floor_name: floor_name,
          group_name: minor_group_name,
          minor_name: minor_name,
          tag_name: tag_name,
          floor_token: parsed && parsed[:floor_token],
          major_code: parsed && parsed[:major_code],
          minor_code: parsed && parsed[:minor_code],
          rm_candidate: rm_candidate,
          status: status,
          mapping_key: mapping_key(parsed, minor_name),
          legacy_mapping_key: mapping_key(parsed, raw_minor_name)
        }
      end

      def parse_tag(tag_name)
        text = tag_name.to_s.strip
        return nil if text.empty?

        parts = text.split('_')
        return nil if parts.length < 3

        {
          floor_token: parts[0],
          major_code: parts[1].to_s.upcase,
          minor_code: parts[2..].join('_').upcase
        }
      end

      def rm_tag?(parsed)
        return false unless parsed

        parsed[:major_code] == 'RM' ||
          parsed[:minor_code] == 'RM' ||
          parsed[:minor_code].start_with?('RM_')
      end

      def status_for(tag_name, parsed, rm_candidate)
        return 'no_tag' if tag_name.to_s.empty?
        return 'invalid_tag' unless parsed
        return 'rm' if rm_candidate

        'non_rm'
      end

      def match_for(row, group_name, entries, mappings)
        return nil unless row[:rm_candidate]

        entry_names = entries.map { |entry| entry[:name] }
        saved_entry = mappings.dig(group_name, row[:mapping_key])
        return { entry_name: saved_entry, source: 'saved' } if saved_entry && entry_names.include?(saved_entry)

        legacy_entries = Array(row[:legacy_mapping_keys]).filter_map { |key| mappings.dig(group_name, key) }.uniq
        if legacy_entries.length == 1 && entry_names.include?(legacy_entries.first)
          return { entry_name: legacy_entries.first, source: 'saved' }
        end

        index = entries.each_with_object({}) do |entry, memo|
          memo[normalize_name(entry[:name])] = entry[:name]
        end

        match_keys(row).each do |key|
          entry_name = index[key]
          return { entry_name: entry_name, source: 'auto' } if entry_name
        end

        nil
      end

      def match_keys(row)
        key = normalize_name(remove_floor_prefix(row[:minor_name], row[:floor_name]))
        [key, remove_space_keyword(key)].uniq
      end

      def remove_floor_prefix(minor_name, floor_name)
        name = minor_name.to_s.strip
        floor = floor_name.to_s.strip
        return name if floor.empty?

        name.sub(/\A#{Regexp.escape(floor)}(?:\s+|[_-]+)/, '')
      end

      def mapping_key(parsed, minor_name)
        major = parsed ? parsed[:major_code].to_s : 'NO_TAG'
        minor = parsed ? parsed[:minor_code].to_s : 'NO_TAG'
        "#{major}/#{minor}/#{normalize_name(minor_name)}"
      end

      def normalize_name(name)
        text = name.to_s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace).strip
        text = strip_rm_suffix(text)
        text = text.gsub(/\s+/, '')
        text = text.gsub('(공간)', '')
        text = text.gsub('（공간）', '')
        text
      end

      def remove_space_keyword(name)
        name.to_s.gsub('공간', '')
      end

      def rm_group_name?(name)
        name.to_s.end_with?(RM_SUFFIX)
      end

      def strip_rm_suffix(name)
        text = name.to_s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace).strip
        text.end_with?(RM_SUFFIX) ? text[0...(text.length - RM_SUFFIX.length)] : text
      end

      def tag_name_for(entity)
        layer = entity.layer if entity.respond_to?(:layer)
        name = layer.name.to_s.strip if layer && layer.respond_to?(:name)
        return '' if name.nil? || name.empty? || %w[Untagged Layer0].include?(name)

        name
      rescue StandardError
        ''
      end

      def child_entities_for(entity)
        return [] unless entity_valid?(entity)
        return entity.entities.to_a if entity.respond_to?(:entities)
        return entity.definition.entities.to_a if entity.respond_to?(:definition) && entity.definition.respond_to?(:entities)

        []
      end

      def container?(entity)
        entity_valid?(entity) &&
          ((defined?(Sketchup::Group) && entity.is_a?(Sketchup::Group)) ||
            (defined?(Sketchup::ComponentInstance) && entity.is_a?(Sketchup::ComponentInstance)))
      end

      def entity_valid?(entity)
        return false unless entity
        return entity.valid? if entity.respond_to?(:valid?)

        true
      rescue StandardError
        false
      end

      def entity_name(entity)
        entity.respond_to?(:name) ? entity.name.to_s : ''
      end

      def entity_key(entity)
        return entity.persistent_id if entity.respond_to?(:persistent_id)

        entity.object_id
      end

      def find_entity(entity_id)
        model = Sketchup.active_model
        return nil unless model

        if model.respond_to?(:find_entity_by_persistent_id)
          model.find_entity_by_persistent_id(entity_id.to_i)
        end
      rescue StandardError
        nil
      end

      def saved_mappings
        text = Sketchup.active_model.get_attribute(DEFAULTS_SECTION, MAPPINGS_KEY, '{}').to_s
        parsed = JSON.parse(text)
        parsed.is_a?(Hash) ? parsed : {}
      rescue StandardError
        {}
      end

      def save_mappings(mappings)
        Sketchup.active_model.set_attribute(DEFAULTS_SECTION, MAPPINGS_KEY, JSON.generate(mappings))
      end

      def last_group
        Sketchup.active_model.get_attribute(DEFAULTS_SECTION, LAST_GROUP_KEY, nil)
      rescue StandardError
        nil
      end
    end
  end
end
