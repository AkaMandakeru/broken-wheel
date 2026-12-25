# frozen_string_literal: true

# OpenAPI schemas for clubs, events, support and
# moderation (spec/requests/api/v1). Kept beside the specs rather than in
# swagger_helper.rb, which is shared.
module SocialSchemas
  NULLABLE_STRING = { type: :string, nullable: true }.freeze
  NULLABLE_NUMBER = { type: :number, nullable: true }.freeze
  NULLABLE_DATE_TIME = { type: :string, format: "date-time", nullable: true }.freeze
  DATE_TIME = { type: :string, format: "date-time" }.freeze
  IMAGE = { "$ref" => "#/components/schemas/image" }.freeze
  USER = { "$ref" => "#/components/schemas/user_summary" }.freeze

  def self.data(schema) = { type: :object, required: [ "data" ], properties: { data: schema } }

  def self.page(item) = {
    type: :object, required: %w[data meta],
    properties: { data: { type: :array, items: item }, meta: { "$ref" => "#/components/schemas/page_meta" } }
  }

  def self.list(item) = { type: :object, required: [ "data" ], properties: { data: { type: :array, items: item } } }

  ATTACHED_WORKOUT = {
    type: :object, nullable: true,
    required: %w[id sport workout_date distance_km duration_minutes],
    properties: {
      id: { type: :integer },
      sport: NULLABLE_STRING,
      workout_date: { type: :string, format: :date, nullable: true },
      distance_km: NULLABLE_NUMBER,
      duration_minutes: { type: :integer, nullable: true }
    }
  }.freeze

  # --- Clubs -----------------------------------------------------------------

  CLUB = {
    type: :object, required: %w[id name description sport member_count created_at created_by member],
    properties: {
      id: { type: :integer }, name: { type: :string }, description: NULLABLE_STRING,
      sport: { type: :string, nullable: true, enum: Club::SPORTS + [ nil ] },
      member_count: { type: :integer }, created_at: DATE_TIME, created_by: USER,
      member: { type: :boolean, description: "Whether the viewer belongs to the club" }
    }
  }.freeze

  CLUB_DETAIL = CLUB.merge(
    required: CLUB[:required] + %w[my_membership members],
    properties: CLUB[:properties].merge(
      my_membership: {
        type: :object, nullable: true, required: %w[role joined_at],
        properties: { role: { type: :string, enum: %w[admin member] }, joined_at: DATE_TIME }
      },
      members: {
        type: :array,
        items: {
          type: :object, required: %w[role joined_at user],
          properties: { role: { type: :string, enum: %w[admin member] }, joined_at: DATE_TIME, user: USER }
        }
      }
    )
  ).freeze

  # --- Events ----------------------------------------------------------------

  EVENT_PARTICIPATION = {
    type: :object, nullable: true,
    required: %w[id event_id status workout_id selected_distance_km workout pace_min_per_km],
    properties: {
      id: { type: :integer },
      event_id: { type: :integer },
      status: { type: :string, enum: %w[going completed], description: "completed once a workout is linked" },
      bib_number: NULLABLE_STRING,
      notes: NULLABLE_STRING,
      workout_id: { type: :integer, nullable: true },
      selected_distance_km: NULLABLE_NUMBER,
      workout: ATTACHED_WORKOUT,
      pace_min_per_km: NULLABLE_NUMBER
    }
  }.freeze

  EVENT = {
    type: :object,
    required: %w[id title description sport status location season_id event_date distance_km distances participants_count image my_participation],
    properties: {
      id: { type: :integer },
      title: { type: :string },
      description: NULLABLE_STRING,
      sport: NULLABLE_STRING,
      status: { type: :string, enum: Event::STATUSES },
      location: NULLABLE_STRING,
      season_id: { type: :integer, nullable: true },
      event_date: NULLABLE_DATE_TIME,
      distance_km: NULLABLE_NUMBER,
      distances: { type: :array, items: { type: :number }, description: "Distances (km) to pick from; empty when there is no choice" },
      participants_count: { type: :integer },
      image: IMAGE,
      my_participation: EVENT_PARTICIPATION
    }
  }.freeze

  EVENT_DETAIL = EVENT.merge(
    required: EVENT[:required] + %w[distance_counts available_workouts],
    properties: EVENT[:properties].merge(
      distance_counts: {
        type: :array,
        items: { type: :object, required: %w[distance_km count], properties: { distance_km: { type: :number }, count: { type: :integer } } }
      },
      available_workouts: {
        type: :array, items: ATTACHED_WORKOUT,
        description: "The viewer's recent workouts to link as a result; empty once one is linked"
      }
    )
  ).freeze

  EVENT_LISTS = {
    type: :object, required: [ "data" ],
    properties: {
      data: {
        type: :object, required: %w[upcoming past],
        properties: { upcoming: { type: :array, items: EVENT }, past: { type: :array, items: EVENT } }
      }
    }
  }.freeze

  PARTICIPATION_INPUT = {
    type: :object,
    properties: {
      participation: {
        type: :object,
        properties: {
          workout_id: { type: :integer, nullable: true }, bib_number: { type: :string },
          notes: { type: :string }, selected_distance_km: { type: :number, description: "Required when the event offers distances" }
        }
      }
    }
  }.freeze

  # --- Support ---------------------------------------------------------------

  SUPPORT_MESSAGE = {
    type: :object, required: %w[id body from_admin created_at],
    properties: { id: { type: :integer }, body: { type: :string }, from_admin: { type: :boolean }, created_at: DATE_TIME }
  }.freeze

  SUPPORT_TICKET = {
    type: :object, required: %w[id subject category source status messages_count created_at last_message_at],
    properties: {
      id: { type: :integer },
      subject: { type: :string },
      category: { type: :string, enum: SupportTicket::CATEGORIES },
      source: { type: :string, enum: SupportTicket::SOURCES },
      status: { type: :string, enum: SupportTicket::STATUSES },
      messages_count: { type: :integer },
      created_at: DATE_TIME,
      last_message_at: DATE_TIME
    }
  }.freeze

  SUPPORT_TICKET_DETAIL = SUPPORT_TICKET.merge(
    required: SUPPORT_TICKET[:required] + [ "messages" ],
    properties: SUPPORT_TICKET[:properties].merge(messages: { type: :array, items: SUPPORT_MESSAGE })
  ).freeze

  # --- Moderation ------------------------------------------------------------

  CONTENT_REPORT = {
    type: :object, required: %w[id reportable_type reportable_id reason status created_at],
    properties: {
      id: { type: :integer },
      reportable_type: { type: :string, enum: ContentReport::ACCEPTED_TYPES },
      reportable_id: { type: :integer },
      reason: { type: :string, enum: ContentReport::REASONS },
      details: NULLABLE_STRING,
      status: { type: :string, enum: ContentReport::STATUSES },
      created_at: DATE_TIME
    }
  }.freeze

  USER_BLOCK = {
    type: :object, required: %w[blocked_at user],
    properties: { blocked_at: DATE_TIME, user: USER }
  }.freeze
end
