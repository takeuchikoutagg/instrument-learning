module Api
  class DepartmentsController < ApplicationController
    def index
      render json: { departments: Department.ordered.map { |d| { id: d.id, name: d.name } } }
    end
  end
end
