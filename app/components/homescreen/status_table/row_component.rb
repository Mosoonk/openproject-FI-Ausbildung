# frozen_string_literal: true

#-- copyright
# OpenProject is an open source project management software.
# Copyright (C) the OpenProject GmbH
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License version 3.
#
# See COPYRIGHT and LICENSE files for more details.
#++

module Homescreen
  module StatusTable
    class RowComponent < OpPrimer::BorderBoxRowComponent
      alias_method :work_package, :model

      def subject
        render(Primer::Beta::Link.new(href: helpers.work_package_path(work_package), font_weight: :bold)) { work_package.subject }
      end

      def status = work_package.status.name

      def assignee = work_package.assigned_to&.name
    end
  end
end
