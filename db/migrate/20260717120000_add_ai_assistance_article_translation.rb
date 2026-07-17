# Copyright (C) 2012-2026 Zammad Foundation, https://zammad-foundation.org/

class AddAIAssistanceArticleTranslation < ActiveRecord::Migration[8.0]
  def up
    # return if it's a new setup
    return if !Setting.exists?(name: 'system_init_done')

    Permission.create_if_not_exists(
      name:        'admin.ai_assistance_article_translation',
      label:       __('Article Translation'),
      description: __('Manage inline translation of ticket articles of your system.'),
      preferences: { prio: 1338 }
    )

    Setting.create_if_not_exists(
      title:       __('Article Translation'),
      name:        'ai_assistance_article_translation',
      area:        'AI::Assistance',
      description: __('Enable or disable the inline translation of ticket articles.'),
      options:     {},
      state:       false,
      preferences: {
        authentication: true,
        permission:     ['admin.ai_assistance_article_translation'],
      },
      frontend:    true,
    )
  end

  def down
    Setting.find_by(name: 'ai_assistance_article_translation')&.destroy
    Permission.find_by(name: 'admin.ai_assistance_article_translation')&.destroy
  end
end
