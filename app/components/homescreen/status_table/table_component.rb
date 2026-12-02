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
    class TableComponent < OpPrimer::BorderBoxTableComponent
      options :number, :title

      columns :subject, :status, :assignee
      main_column :subject

      def headers
        [
          [:subject, { caption: WorkPackage.human_attribute_name(:subject) }],
          [:status, { caption: WorkPackage.human_attribute_name(:status) }],
          [:assignee, { caption: WorkPackage.human_attribute_name(:assigned_to) }]
        ]
      end

      def wrapper_uniq_by = number

      def mobile_title = title
    end
  end
end
