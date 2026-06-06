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
    ].each { |const_name| remove_const(const_name) if const_defined?(const_name, false) }

    EXTENSION_NAME = 'RM Color Helper'.freeze
    EXTENSION_VERSION = '0.1.0'.freeze
    EXTENSION_CREATOR = 'ULOL'.freeze
    EXTENSION_COPYRIGHT = '2026 ULOL'.freeze
    EXTENSION_DESCRIPTION = 'RM_Color.md 기반 공간별 SketchUp 재질 생성 및 적용 도구입니다.'.freeze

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
