# encoding: UTF-8

module ULOL
  module RMHelper
    class MaterialCatalog
      FACE_KEYS = %i[frontface backface].freeze
      GROUP_CODE_PATTERN = /\A[A-Z][A-Z0-9]*\z/.freeze
      ENTRY_CODE_PATTERN = /\A[A-Z][A-Za-z0-9]*\z/.freeze
      FACE_SUFFIXES = { frontface: 'front', backface: 'back' }.freeze

      attr_reader :groups, :data_dir

      def self.load(data_dir)
        new(load_groups(data_dir), data_dir)
      end

      def self.load_groups(data_dir)
        pattern = File.join(data_dir, '*.json')
        Dir.glob(pattern).sort.each_with_object({}) do |path, groups|
          payload = JSON.parse(File.read(path, encoding: 'UTF-8'))
          group_name = payload['name'].to_s.strip
          group_name = File.basename(path, '.json') if group_name.empty?
          group_code = payload['code'].to_s.strip
          validate_code!(group_code, GROUP_CODE_PATTERN, path, '시설 유형 code')
          groups[group_name] = normalize_entries(payload.fetch('entries', []), path, group_name, group_code)
        end
      end

      def self.normalize_entries(entries, path, group_name, group_code)
        entries.map do |entry|
          name = entry.fetch('name').to_s.strip
          raise ArgumentError, "#{path}: name이 비어 있습니다." if name.empty?

          code = entry['code'].to_s.strip
          validate_code!(code, ENTRY_CODE_PATTERN, path, "#{name}의 code")
      
          type = entry['type'].to_s.strip
      
          faces = FACE_KEYS.each_with_object({}) do |face_key, memo|
            face = normalize_face(entry[face_key.to_s])
            memo[face_key] = face if face
          end
          raise ArgumentError, "#{path}: #{name}에 frontface가 없습니다." unless faces[:frontface]

          assign_material_names(faces, group_code, code)
      
          { name: name, code: code, group_code: group_code, type: type, faces: faces }
        end
      end

      def self.assign_material_names(faces, group_code, entry_code)
        material_faces = faces.reject do |_face_key, face|
          default_material_name?(face[:material_name])
        end
        multiple_materials = material_faces.length > 1

        material_faces.each do |face_key, face|
          base_name = "RM_#{group_code}_#{entry_code}"
          face[:material_name] = if multiple_materials
                                   "#{base_name}_#{FACE_SUFFIXES.fetch(face_key)}"
                                 else
                                   base_name
                                 end
        end
      end

      def self.validate_code!(code, pattern, path, label)
        return if pattern.match?(code)

        display_path = path.to_s.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
        raise ArgumentError, "#{display_path}: #{label}는 영문 명명 규칙에 맞아야 합니다."
      end

      def self.default_material_name?(name)
        text = name.to_s.strip
        text.empty? || text == '기본재질'
      end

      def self.normalize_face(face)
        return nil unless face

        rgb = Array(face.fetch('rgb')).map { |value| clamp_color(value) }
        raise ArgumentError, 'rgb는 [r, g, b] 형식이어야 합니다.' unless rgb.length == 3

        {
          red: rgb[0],
          green: rgb[1],
          blue: rgb[2],
          material_name: face['material'].to_s.strip
        }
      end

      def self.clamp_color(value)
        [[value.to_i, 0].max, 255].min
      end

      def initialize(groups, data_dir)
        @groups = groups
        @data_dir = data_dir
      end

      def payload
        {
          data_dir: @data_dir,
          groups: @groups.map do |group_name, entries|
            {
              name: group_name,
              entries: entries.map do |entry|
                {
                  name: entry[:name],
                  code: entry[:code],
                  type: entry[:type],
                  faces: entry[:faces].each_with_object({}) do |(face_key, face), memo|
                    memo[face_key] = face.merge(hex: hex(face))
                  end
                }
              end
            }
          end
        }
      end

      def find(group_name, entry_name)
        entry = @groups.fetch(group_name).find { |item| item[:name] == entry_name }
        raise ArgumentError, '공간 항목을 찾을 수 없습니다.' unless entry

        entry
      end

      def entries_for(group_name)
        @groups.fetch(group_name, [])
      end

      def config_path_for(group_name)
        group_name = group_name.to_s.strip
        return nil if group_name.empty?

        pattern = File.join(@data_dir, '*.json')
        Dir.glob(pattern).find do |path|
          payload = JSON.parse(File.read(path, encoding: 'UTF-8'))
          name = payload['name'].to_s.strip
          name = File.basename(path, '.json') if name.empty?
          name == group_name
        rescue StandardError
          false
        end
      end

      private

      def hex(color)
        format('#%02X%02X%02X', color[:red], color[:green], color[:blue])
      end
    end
  end
end
