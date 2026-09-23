# encoding: UTF-8

require 'sketchup.rb'
require 'extensions.rb'

module ULOL
  module RMHelper
    %i[
      EXTENSION
      EXTENSION_NAME
      EXTENSION_VERSION
      EXTENSION_CREATOR
      EXTENSION_COPYRIGHT
      EXTENSION_DESCRIPTION
      RM_HELPER_DICT
      RM_HELPER_LEGACY_DICT
      RM_HELPER_SPACE_TYPE_KEY
      RM_HELPER_GROUP_KEY
      RM_HELPER_ENTRY_KEY
    ].each { |const_name| remove_const(const_name) if const_defined?(const_name, false) }
    
    RM_HELPER_DICT = 'RM_Space'.freeze
    RM_HELPER_LEGACY_DICT = 'RM_helper'.freeze
    RM_HELPER_SPACE_TYPE_KEY = 'SpaceType'.freeze
    RM_HELPER_GROUP_KEY = 'GroupName'.freeze
    RM_HELPER_ENTRY_KEY = 'EntryName'.freeze

    EXTENSION_NAME = 'SeoulSpace RM Helper'.freeze
    EXTENSION_VERSION = '1.0.4'.freeze
    EXTENSION_CREATOR = 'DKIM'.freeze
    EXTENSION_COPYRIGHT = '2026 ULOL'.freeze
    EXTENSION_DESCRIPTION = '공간별 SketchUp 재질 생성 및 적용 도구입니다.'.freeze

    EXTENSION = SketchupExtension.new(
      EXTENSION_NAME,
      File.join(__dir__, 'rm_helper', 'core')
    )
    EXTENSION.description = EXTENSION_DESCRIPTION
    EXTENSION.version = EXTENSION_VERSION
    EXTENSION.creator = EXTENSION_CREATOR
    EXTENSION.copyright = EXTENSION_COPYRIGHT

    Sketchup.register_extension(EXTENSION, true)
  end
end
