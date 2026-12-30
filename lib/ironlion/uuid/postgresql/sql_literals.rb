# frozen_string_literal: true

module IronLion
  module UUID
    # SQL quoting for IronLion::UUID::PostgreSQL and IronLion::UUID::PostgreSQL::FieldSql.
    module SqlLiterals
      private

      def identifier(name) = %("#{name.to_s.gsub('"', '""')}")

      def table_identifier(name)
        name.to_s.split(".", -1).map { identifier(it) }.join(".")
      end

      def literal(value)
        value.nil? ? "''" : "'#{value.to_s.gsub("'", "''")}'"
      end
    end
  end
end
