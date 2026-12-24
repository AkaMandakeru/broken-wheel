# frozen_string_literal: true

# One event's page: how many chose each distance (counts only, never who is
# going or their results) and — when the viewer hasn't linked a result — the
# workouts they could link. `params[:participation]` is the viewer's own;
# `params[:available_workouts]` the candidates.
class EventDetailResource < EventResource
  attribute :my_participation do |_event|
    participation = params[:participation]
    participation && EventParticipationResource.new(participation).serializable_hash
  end

  attribute :distance_counts do |event|
    event.participation_counts_by_distance.sort.map { |distance, count| { distance_km: distance, count: count } }
  end

  attribute :available_workouts do |_event|
    AttachedWorkoutResource.new(params[:available_workouts] || []).serializable_hash
  end
end
