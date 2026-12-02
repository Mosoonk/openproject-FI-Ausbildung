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
  class TrainingDashboardSettingsController < ApplicationController
    layout "global"
    authorization_checked! :show, :update
    before_action :authorize_dashboard_settings

    def show; end

    def update
      return render_invalid("invalid_types") unless valid_type_ids?
      return render_invalid("invalid_statuses") unless valid_status_ids?

      Setting.training_dashboard_task_type_ids = task_type_ids
      status_ids.each { |name, ids| Setting[name] = ids }
      flash[:notice] = t(:notice_successful_update)
      redirect_to training_dashboard_settings_path
    end

    private

    def authorize_dashboard_settings
      render_403 unless TrainingDashboardQuery.allowed?(current_user)
    end

    def task_type_ids
      @task_type_ids ||= params.expect(settings: [{ training_dashboard_task_type_ids: [] }])
        .fetch(:training_dashboard_task_type_ids) { raise ActionController::ParameterMissing, :training_dashboard_task_type_ids }
        .compact_blank.uniq
    end

    def valid_type_ids?
      (task_type_ids - Type.where(id: task_type_ids).pluck(:id).map(&:to_s)).empty?
    end

    def status_ids
      @status_ids ||= params.fetch(:settings).permit(TrainingDashboardQuery::STATUS_SETTINGS.index_with { [] })
        .to_h.transform_values { |ids| ids.compact_blank.uniq }
    end

    def valid_status_ids?
      ids = status_ids.values.flatten
      (ids - Status.where(id: ids).pluck(:id).map(&:to_s)).empty?
    end

    def render_invalid(message)
      flash.now[:error] = t("home_dashboard.#{message}")
      render :show, status: :unprocessable_entity
    end
  end
end
