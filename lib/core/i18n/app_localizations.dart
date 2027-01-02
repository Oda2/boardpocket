import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../data/models/challenge.dart';
import '../utils/category_normalize.dart';
import '../../data/models/challenge_translations.dart';

class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  /// Keys defined for [locale]. Exposed so tests can assert that every
  /// locale keeps the exact same set of translations.
  static Set<String> availableKeys(Locale locale) =>
      _localizedValues[locale.languageCode]?.keys.toSet() ?? <String>{};

  /// Raw translation table for [locale] (empty for an unsupported
  /// locale). Exposed so tests can assert placeholder parity between
  /// locales, not just key parity (P1-42).
  static Map<String, String> valuesFor(Locale locale) => Map.unmodifiable(
    _localizedValues[locale.languageCode] ?? const <String, String>{},
  );

  /// Language codes the app ships translations for, in the order the
  /// language picker lists them.
  static const supportedLanguageCodes = ['en', 'pt', 'es'];

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'app_name': 'BoardPocket',
      'settings': 'Settings',
      'appearance': 'Appearance',
      'dark_mode': 'Dark Mode',
      'theme': 'Theme',
      'theme_system': 'System',
      'theme_light': 'Light',
      'theme_dark': 'Dark',
      'select_theme': 'Select theme',
      'language': 'Language',
      'english_us': 'English (US)',
      'portuguese': 'Portuguese',
      'spanish': 'Spanish',
      'data_backup': 'Data & Backup',
      'catalog': 'Game Catalog',
      'catalog_desc': 'Catalog version {version}. Updates are manual: nothing is downloaded in the background.',
      'catalog_check': 'Check for updates',
      'catalog_up_to_date': 'Catalog is already up to date.',
      'catalog_available': 'Version {version} available: +{added} new, {updated} updated, {deleted} removed ({kb} KB).',
      'catalog_update_now': 'Update now',
      'catalog_not_now': 'Not now',
      'catalog_updated': 'Catalog updated to version {version}.',
      'catalog_update_failed':
          'Could not update the catalog. Nothing was changed.',
      'catalog_needs_app': 'A newer catalog needs a newer app version.',
      'onb_title_1': 'Your collection, your plays',
      'onb_body_1': 'Register your board games, track every play and see who is winning at your table.',
      'onb_title_2': 'Score keeper and randomizers',
      'onb_body_2': 'Round-by-round scoring, dice, first-player picker and more, ready for game night.',
      'onb_title_3': 'Wishlist and rankings',
      'onb_body_3':
          'Keep the games you want next and rank the ones you already own.',
      'onb_next': 'Next',
      'onb_skip': 'Skip',
      'onb_enter': 'Enter',
      'onb_title_4': 'Ludopedia integration',
      'onb_body_4': 'Connect your Ludopedia access token in Settings to bring covers, player count, play time and complexity into your games.',
      'onb_name_label': 'Your name (optional)',
      'catalog_base_title': 'Full catalog base',
      'catalog_base_body': 'Download the complete base to search, read descriptions and rules for {games} games even offline. {size}, one time only. We recommend Wi-Fi.',
      'catalog_base_download': 'Download now',
      'catalog_base_later': 'Later',
      'catalog_base_downloading': 'Downloading the base...',
      'catalog_base_done':
          'Full base downloaded. Rules are now available offline.',
      'catalog_base_failed':
          'Could not download the base. Nothing was changed; try again.',
      'catalog_base_no_connection':
          'No internet connection. Check your network and try again.',
      'catalog_base_timeout':
          'The download took too long. Check your connection and try again.',
      'catalog_base_cancelled': 'Download cancelled. Nothing was changed.',
      'catalog_base_unavailable': 'The full base is not published yet. Search and covers keep working; try again later.',
      'catalog_base_migrations_failed': 'Base downloaded, but the catalog update failed. Try updating in Settings.',
      'catalog_state_missing': 'Full base not downloaded. Search and covers work offline; descriptions and rules need the download.',
      'catalog_state_ready':
          'Full base downloaded: version {version}, {size} on this device.',
      'catalog_state_outdated': 'A newer catalog is available.',
      'catalog_base_delete': 'Delete downloaded base',
      'catalog_base_delete_confirm': 'Delete the downloaded base? Search and covers keep working; descriptions and rules will need a new download.',
      'catalog_base_deleted': 'Downloaded base deleted.',
      'catalog_invite_body':
          'Download the full base to see descriptions and rules offline.',
      'upgrade_notice_title': 'The game base is now a download',
      'upgrade_notice_body': 'To keep the app light and the catalog always current, the full base ({size}) is now downloaded separately, one time only. Your collection is untouched and search keeps working meanwhile.',
      'settings_help': 'Help',
      'settings_help_desc': 'See the welcome tutorial again',
      'export_import_desc':
          'Export or import your entire collection as a JSON file.',
      'export_json': 'Export JSON',
      'import_json': 'Import JSON',
      'about': 'About',
      'version': 'Version',
      'privacy_policy': 'Privacy Policy',
      'collection': 'Collection',
      'wishlist': 'Wishlist',
      'randomizer': 'Randomizer',
      'name_draw': 'Name Draw',
      'finger_picker': 'Finger Picker',
      'challenge': 'Challenge',
      'add_game': 'Add game',
      'edit_game': 'Edit Game',
      'title': 'Title',
      'players': 'Players',
      'time': 'Time',
      'category': 'Category',
      'complexity': 'Complexity',
      'description': 'Description',
      'save': 'Save',
      'cancel': 'Cancel',
      'delete': 'Delete',
      'edit': 'Edit',
      'buy': 'Buy',
      'confirm_delete': 'Confirm Delete',
      'delete_game_confirm': 'Are you sure you want to delete this game?',
      'delete_named_confirm': 'Are you sure you want to delete "{name}"?',
      'total_plays': 'Total Plays',
      'win_rate': 'Win Rate',
      'last_played': 'Last Played',
      'never': 'Never',
      'board_games_collector': 'Board Games Collector',
      'search_games': 'Search games...',
      'no_games_found': 'No games found',
      'start_collection': 'Start your collection by adding a game',
      'backup_exported': 'Backup exported successfully!',
      'backup_imported': 'Backup imported successfully!',
      'error_exporting': 'Error exporting backup',
      'error_importing': 'Error importing backup',
      'save_error': 'Could not save. Please try again.',
      'delete_error': 'Could not delete. Please try again.',
      'load_error': 'Something went wrong while loading.',
      'game_not_found': 'Game not found',
      'try_again': 'Try again',
      'go_back': 'Go back',
      'import_cancelled': 'Import cancelled',
      'import_confirm_title': 'Replace all data?',
      'import_confirm_body': 'This backup has {games} games, {plays} plays, {wishlist} wishlist items and {players} players. Importing replaces everything currently in the app.',
      'invalid_backup': 'That file is not a valid BoardPocket backup.',
      'select_language': 'Select Language',
      'no_games_yet': 'No games yet',
      'tap_to_add_first_game': 'Tap + to add your first game',
      'your_wishlist_is_empty': 'Your wishlist is empty',
      'add_games_you_want': 'Add games you want to buy',
      'all': 'All',
      'collection_counter': '{games} games \u2022 {plays} plays',
      'recently_played': 'Recently played',
      'your_games': 'Your games',
      'see_all': 'See all',
      'sort_by': 'Sort by',
      'sort_recent': 'Most recent',
      'sort_name': 'Name',
      'sort_most_played': 'Most played',
      'sort_complexity': 'Complexity',
      'add_another_game': 'Add another game',
      'expand_collection': 'Grow your collection',
      'plays_count': '{count} plays',
      'wins_percent': '{percent}% wins',
      'win_count_one': '{count} win',
      'win_count_many': '{count} wins',
      'show_more_days': 'Show more days',
      'no_results_title': 'No games match',
      'no_results_subtitle': 'Try another search or clear the filters.',
      'clear_filters': 'Clear filters',
      'game_night': 'Game Night',
      'choose_your_fate': 'Choose your fate',
      'who_starts': 'Who starts the game? Pick a method below.',
      'finger_picker_desc': 'Everyone place a finger on the screen.',
      'name_draw_desc': 'Randomly select from your groups.',
      'challenges_desc': 'Mini-games to decide the winner.',
      'randomly_select_player': 'Randomly select a player',
      'enter_player_name': 'Enter player name...',
      'no_players_yet': 'No players yet',
      'add_players_to_start': 'Add players to start drawing',
      'drawing': 'Drawing...',
      'draw_winner': 'DRAW WINNER',
      'the_winner_is': 'THE WINNER IS',
      'draw_again': 'DRAW AGAIN',
      'tap_to_close': 'Tap anywhere to close',
      'add_players': 'Add Players',
      'session_other_game': 'A session from another game is in progress. Starting here discards it.',
      'game_master': 'Game Master',
      'first_player_decider': 'FIRST PLAYER DECIDER',
      'shuffle_challenge': 'SHUFFLE CHALLENGE',
      'winner_takes_lead': 'The winner takes the lead',
      'new_board_game': 'New Board Game',
      'upload_cover': 'Upload High-Res Cover',
      'game_title': 'Game Title',
      'enter_game_title': 'Enter game title',
      'play_time': 'Play Time',
      'add_to_collection': 'Add to Collection',
      'light': 'Light',
      'medium': 'Medium',
      'heavy': 'Heavy',
      'expert': 'Expert',
      'never_played': 'Never played',
      'add_play_session': 'Add a play session',
      'won': 'Won',
      'lost': 'Lost',
      'days_ago': 'days ago',
      'weeks_ago': 'weeks ago',
      'months_ago': 'months ago',
      'today': 'today',
      'yesterday': 'yesterday',
      'fingers_count': 'fingers',
      'finger': 'finger',
      'fingers': 'fingers',
      'tap_to_add_fingers': 'Tap screen to add fingers',
      'add_more_fingers_or_start': 'Add more fingers or start',
      'start_selection': 'START SELECTION',
      'selecting': 'Selecting...',
      'clear_all': 'Clear all',
      'keep_fingers_pressed': 'Keep fingers pressed!',
      'finger_number_won': 'Finger # won!',
      'play_again': 'PLAY AGAIN',
      'add_at_least_two_fingers': 'Add at least 2 fingers!',
      'seconds': 'SECONDS',
      'winner_selected': 'Winner Selected!',
      'random_game_picker': 'Random Game',
      'pick_random_game': 'PICK RANDOM GAME',
      'pick_again': 'PICK AGAIN',
      'no_games_to_pick': 'No games to pick',
      'add_games_to_use_picker':
          'Add games to your collection to use the picker',
      'tap_to_pick_game': 'Tap the button to pick a random game',
      'game_available': 'game available',
      'games_available': 'games available',
      'tap_card_to_view_details': 'Tap the card to view game details',
      'random_game_picker_desc': 'Let fate choose your next board game.',
      'ranking': 'Ranking',
      'statistics': 'Statistics',
      'games_ranking': 'Games Ranking',
      'add_games_to_see_ranking': 'Add games to see the ranking',
      'no_games_played_yet': 'No games played yet',
      'wins_vs_losses': 'Wins vs Losses',
      'wins': 'Wins',
      'losses': 'Losses',
      'no_plays_recorded': 'No plays recorded',
      'most_played_games': 'Most Played Games',
      'game': 'Game',
      'plays': 'Plays',
      'win_rate_short': 'Win %',
      'performance_overview': 'Performance',
      'highlights': 'Highlights',
      'games_played': 'Games played',
      'average_plays_per_game': 'Avg. plays per game',
      'neutral_plays': 'Neutral plays',
      'best_win_streak': 'Best win streak',
      'current_streak': 'Current streak',
      'play_time_total': 'Play time',
      'average_session_time': 'Average session',
      'most_played_game': 'Most played game',
      'best_win_rate_game': 'Best win rate (3+ games)',
      'top_category': 'Top category',
      'category_breakdown': 'By category',
      'activity': 'Activity',
      'activity_last_days': 'Last {days} days',
      'activity_summary': '{plays} in the last {days} days',
      'loss_count_one': '{count} loss',
      'loss_count_many': '{count} losses',
      'last_played_on': 'Last played {date}',

      // Dice Roller Screen
      'dice_roller': 'Dice Roller',
      'dice_roller_desc': 'Pick your dice and roll them.',
      'score_keeper': 'Score Keeper',
      'score_keeper_desc': 'Track points round by round.',
      'score_new': 'New score match',
      'start_match': 'Start match',
      'score_game_title': 'Game title',
      'score_default_game_title': 'Board game',
      'score_players': 'Players',
      'score_add_player': 'Add player',
      'score_target': 'Target',
      'score_free': 'Free',
      'score_start': 'Start',
      'score_round': 'Round {round}',
      'score_add_round': 'Add round',
      'score_points': 'Points',
      'score_remaining': '{points} to go',
      'score_undo': 'Undo round',
      'score_finish': 'Finish match',
      'score_abandon': 'Abandon match',
      'score_winner': 'Winner',
      'score_rematch': 'Rematch',
      'score_resume': 'Match in progress',
      'active_filters': 'Active filters',
      'back_to_score_home': 'Back to score home',
      'score_resume_action': 'Resume match',
      'score_table_summary': 'Table summary',
      'score_matches_count': '{n} matches played',
      'score_most_wins': 'Most wins: {name} ({n})',
      'score_min_players': 'Pick at least 2 players',
      'score_game_search': 'Search your collection or type a game name',
      'score_suggest_game': 'Suggest a game',
      'score_suggestions': 'Suggestions',
      'score_no_collection_games': 'No saved games yet. Type a name or add games to your collection for suggestions.',
      'score_invalid_target': 'Enter a target greater than 0',
      'score_invalid_points': 'Enter a valid number for every player',
      'score_current_total': 'Current: {points}',
      'score_total_after': 'Total: {total}',
      'score_target_reached_title': '{players} reached the highest score!',
      'score_target_reached_body': '{players} reached {score} points. End the game or keep playing to define the remaining places.',
      'score_end_game': 'End game',
      'score_continue_for_second': 'Continue for 2nd place',
      'score_tie_title': 'Tie at the target!',
      'score_tie_body':
          '{players} tied at {score} points. Choose how to settle the match.',
      'score_tie_random_winner': 'Pick a random winner',
      'score_tie_continue_leaders': 'Continue with the tied players',
      'score_tie_end_tied': 'End in a tie',
      'score_tie_random_chosen': '{name} was picked as the winner!',
      'score_tie_continued': 'Challenge continues between {players}.',
      'score_target_reached_banner': 'Target reached. End the game or keep playing to define the other places.',
      'score_board_tab': 'Scoreboard',
      'score_analysis_tab': 'Round analysis',
      'score_analysis_title': 'Round-by-round analysis',
      'score_analysis_subtitle': 'Cumulative score curve per player',
      'score_replay_title': 'Match replay',
      'score_replay_round': 'Round {round} of {total}',
      'score_replay_start': 'Start',
      'score_replay_final': 'Final',
      'score_replay_restart': 'Watch again',
      'score_replay_play': 'Play',
      'score_replay_pause': 'Pause',
      'score_analysis_empty': 'Add a round to see the score curves.',
      'score_analysis_section_evolution': 'Evolution',
      'score_analysis_section_stats': 'Statistics',
      'score_analysis_stats_overview': 'Match overview',
      'score_analysis_stats_players': 'Performance by player',
      'score_analysis_rounds': 'Rounds',
      'score_analysis_final_margin': 'Final margin',
      'score_analysis_best_round': 'Best round',
      'score_analysis_most_led': 'Most time leading',
      'score_analysis_longest_streak': 'Longest streak',
      'score_analysis_avg_table': 'Avg / player / round',
      'score_analysis_rounds_led': '{count} of {total} rounds',
      'score_analysis_streak': '{count} in a row',
      'score_analysis_avg_round': 'Avg / round',
      'score_analysis_round_wins': 'Rounds won',
      'score_analysis_std_dev': 'Std. deviation',
      'score_analysis_player_rounds_led': 'Rounds leading',
      'score_analysis_best_streak': 'Best streak',
      'score_analysis_win_rate': '{percent}% of rounds',
      'score_analysis_insights': 'Match reading',
      'score_analysis_leader_gap': '{name} leads by {gap}',
      'score_analysis_tied_lead': 'Tied at the top',
      'score_analysis_lead_changes': 'Lead changes',
      'score_analysis_comeback': '{name} came back from {gap} behind',
      'score_analysis_hottest': '{name} is heating up ({avg}/round lately)',
      'score_analysis_projection':
          '{name} reaches the target in ~{rounds} rounds at this pace',
      'score_analysis_gap_leader': '-{gap} from leader',
      'score_analysis_leading': 'Leading',
      'score_analysis_recent': 'Last 3 rounds',
      'score_analysis_trend': 'Trend',
      'score_analysis_consistency': 'Consistency',
      'score_analysis_zero_rounds': 'Blank rounds',
      'score_analysis_worst_round': 'Worst round',
      'score_analysis_share': 'Share of points',
      'score_analysis_to_target': 'To target',
      'score_analysis_projected': '~{rounds} rounds at this pace',
      'score_analysis_zero_players': 'Blank: {names}',
      'score_analysis_rounds_left': '{count} rounds left',
      'score_analysis_stats_general': 'General',
      'score_analysis_stats_by_player': 'By player',
      'score_analysis_points_share': 'Points share',
      'score_analysis_round_summary': 'Round by round',
      'score_analysis_round_leader': 'Leader: {names} ({total})',
      'score_analysis_round_blank': 'No points scored',
      'score_analysis_player_history': 'Round history',
      'score_analysis_round_chip':
          'R{round}: {points} · {total} pts · #{position}',
      'score_round_best': 'Best: {players}',
      'score_final_standings': 'Final standings',
      'score_rule': 'Scoring',
      'score_rule_standard': 'Highest score wins',
      'score_rule_standard_desc':
          'Adds points every round; the highest total wins.',
      'score_rule_lowest': 'Lowest score wins',
      'score_rule_lowest_desc':
          'Adds points every round; the lowest total wins.',
      'score_rule_catan': 'Catan',
      'score_rule_catan_desc': 'Count settlements, cities, VP cards and the longest road / largest army bonuses.',
      'score_rule_cards': 'Flip 7',
      'score_rule_cards_desc': 'Declare the round cards (e.g. 3, 5, 12, +4, x2). Scores add up automatically: ×N multiplies and ÷N divides number cards, +N/-N apply after them and seven unique numbers add 15. You can type a custom formula too. The Lucky 13 is declared 13! and may sit beside a plain 13.',
      'score_rule_custom': 'Custom',
      'score_rule_custom_desc': 'Define your own scoring items with how many points each unit is worth, then enter the counts every round. Works for Ticket to Ride, Carcassonne and many other games.',
      'score_track_time_title': 'Count match time',
      'score_track_time_desc': 'Counts from start to finish. Turn off to hide the timer and skip the duration.',
      'score_judge_title': 'Table judge',
      'score_judge_desc': 'Optional. The judge does not play or score; only the name is recorded.',
      'score_judge_field': 'Judge name (optional)',
      'score_judge_hint': 'Who is keeping the table?',
      'score_judge_label': 'Judge: {name}',
      'score_duration': 'Duration',
      'score_withdraw': 'Withdraw',
      'score_withdraw_title': 'Mark as withdrawn?',
      'score_withdraw_body': '{name} left the match? Recorded points are kept and they will not join the next rounds.',
      'score_withdrew': 'Withdrew',
      'score_withdraw_done': '{name} withdrew from the match',
      'score_groups_title': 'Teams / groups',
      'score_groups_desc': 'Split players into groups. The group total is the sum of its members.',
      'score_groups_count': 'Groups: {count}',
      'score_groups_add': 'Add group',
      'score_groups_remove': 'Remove group',
      'score_groups_need_two':
          'Assign players to at least two groups to start.',
      'score_group_label': 'Group {index}',
      'score_group_round_preview': 'Group this round: {points}',
      'score_custom_categories': 'Scoring items',
      'score_custom_add': 'Add item',
      'score_custom_edit': 'Edit item',
      'score_custom_name': 'Name',
      'score_custom_points_per_unit': 'Points per unit',
      'score_custom_points_hint': 'e.g. 2, or -1 for a penalty',
      'score_custom_required':
          'Add at least one scoring item for the custom rule.',
      'score_custom_empty':
          'No scoring items yet. Add your own or load a ready-made template.',
      'score_custom_name_required': 'Enter a name for the scoring item.',
      'score_custom_points_invalid':
          'Enter a valid number of points (non-zero integer).',
      'score_custom_unit_points': '× {points} pts',
      'score_templates_title': 'Ready-made templates',
      'score_template_ticket': 'Ticket to Ride',
      'score_template_carcassonne': 'Carcassonne',
      'score_ttr_route_1': '1-car routes',
      'score_ttr_route_2': '2-car routes',
      'score_ttr_route_3': '3-car routes',
      'score_ttr_route_4': '4-car routes',
      'score_ttr_route_5': '5-car routes',
      'score_ttr_route_6': '6-car routes',
      'score_ttr_destinations': 'Completed destination tickets (sum of points)',
      'score_ttr_incomplete': 'Unfinished destination tickets (sum of points)',
      'score_ttr_longest': 'Longest route bonus',
      'score_carc_city_done': 'Completed cities (tiles + shields)',
      'score_carc_city_open': 'Incomplete cities at the end (tiles + shields)',
      'score_carc_road': 'Roads (tiles)',
      'score_carc_monastery_done': 'Completed monasteries',
      'score_carc_monastery_open': 'Incomplete monasteries (1 point each)',
      'score_carc_monastery_neighbors': 'Tiles around incomplete monasteries',
      'score_carc_fields': 'Fields (completed cities adjacent)',
      'score_share_page_group': 'Group',
      'score_cards_label': 'Cards',
      'score_cards_hint': '3, 5, 12, +4, x2',
      'score_cards_invalid': 'Use card numbers and operators separated by commas or spaces (e.g. 3, 5, 12, +4, x2, ÷3).',
      'score_cards_bust': 'Bust',
      'card_scan': 'Recognize cards from photo',
      'card_scan_title': 'Recognized cards',
      'card_scan_total': 'Suggested points: {points}',
      'card_scan_apply': 'Use suggestion',
      'card_scan_retry': 'Try another photo',
      'card_scan_no_cards':
          'No numbered cards recognized. Try a clearer, well-lit photo.',
      'card_scan_error': 'Could not read the photo. Try again.',
      'card_scan_unavailable':
          'Card recognition is available on Android and iOS.',
      'card_scan_card_points': '{card} = {points} pts',
      'card_scan_double': '{card} multiplies the number cards',
      'card_scan_flip7_bonus': 'Seven unique numbers: +15 Flip 7 bonus',
      'card_scan_remove_card': 'Remove this card',
      'card_scan_divide': '{card} divides the number cards',
      'card_scan_formula_title': 'How should it be calculated?',
      'card_scan_formula_standard': 'Operators on numbers only',
      'card_scan_formula_modifiers_first': 'Modifiers before ×N/÷N',
      'card_scan_formula_everything': 'Everything before ×N/÷N',
      'card_scan_round_down': 'round down',
      'card_scan_round_up': 'round up',
      'card_scan_custom_formula': 'Custom formula',
      'card_scan_custom_hint': 'e.g. (3+5) × 2 - 4',
      'card_scan_custom_invalid':
          'Invalid formula. Use numbers, + - × ÷ and parentheses.',
      'card_scan_photo': 'Photo',
      'card_scan_cards_title': 'Identified cards',
      'card_scan_manual_hint': 'Add or adjust the cards and the formula below.',
      'card_scan_add_card': 'Add card',
      'card_scan_add': 'Add',
      'card_scan_card_value': 'Value',
      'card_scan_card_type': 'Card type',
      'card_scan_change_type': 'Change card type',
      'card_scan_increase_value': 'Increase value',
      'card_scan_decrease_value': 'Decrease value',
      'card_scan_kind_number': 'Number card',
      'card_scan_kind_positive': 'Positive modifier (+N)',
      'card_scan_kind_negative': 'Negative modifier (−N)',
      'card_scan_kind_multiply': 'Multiplier (×N)',
      'card_scan_kind_divide': 'Divider (÷N)',
      'card_scan_kind_lucky': 'Lucky 13 (13!)',
      'card_scan_quick_title': 'Quick calculation',
      'card_scan_quick_add': 'Add',
      'card_scan_quick_subtract': 'Subtract',
      'card_scan_quick_multiply': 'Multiply',
      'card_scan_quick_divide': 'Divide',
      'card_scan_reset_formula': 'Use cards formula',
      'score_calculator': 'Calculator',
      'score_calculator_title': 'Quick calculator',
      'score_calculator_basic': 'Basic',
      'score_calculator_advanced': 'Advanced',
      'score_calculator_formula': 'Formula',
      'score_calculator_hint_basic': 'e.g. 10+5-3',
      'score_calculator_hint_advanced': 'e.g. (10+5)×2-10%',
      'score_calculator_invalid': 'Invalid formula',
      'score_calculator_result': '= {value}',
      'score_calculator_apply': 'Apply',
      'score_calculator_clear': 'Clear',
      'score_calculator_backspace': 'Backspace',
      'score_calculator_close': 'Close calculator',
      'score_calculator_basic_hint': '1+1=2, then +1=3 (running total)',
      'score_calculator_advanced_hint': 'e.g. (10+5)×2−10% or 200×30% = 60',
      'score_calculator_percent_hint': 'Use a base value: 100×30% = 30',
      'score_calculator_help': 'How the calculator works',
      'score_calculator_help_title': 'How the calculator works',
      'score_calculator_help_basic_title': 'Basic mode',
      'score_calculator_help_basic': 'Only + and −. Press = to keep the result and continue the sequence: 1+1=2, then +1=3, +1=4.',
      'score_calculator_help_advanced_title': 'Advanced mode',
      'score_calculator_help_advanced':
          'Type or tap formulas with +, −, ×, ÷, parentheses and %.',
      'score_calculator_help_percent_title': 'How percentage works',
      'score_calculator_help_percent_intro': 'The % uses the value before it:',
      'score_calculator_help_percent_multiply': '200 × 30% = 60 (30% of 200)',
      'score_calculator_help_percent_add': '100 + 30% = 130 (adds 30% of 100)',
      'score_calculator_help_percent_subtract':
          '100 − 30% = 70 (removes 30% of 100)',
      'score_calculator_help_percent_alone':
          '30% alone is 0.3 and rounds to 0 — always use a base value.',
      'score_calculator_help_close': 'Got it',
      'score_rule_from_game': 'Scoring preset from the selected game.',
      'score_cat_settlement': 'Settlements',
      'score_cat_city': 'Cities',
      'score_cat_vp_card': 'VP cards',
      'score_cat_longest_road': 'Longest road',
      'score_cat_largest_army': 'Largest army',
      'score_round_preview': 'This round: {points}',
      'score_outside_collection': 'Outside collection',
      'score_outside_hint': 'Not in your collection? It will be saved under played games when the match ends.',
      'score_outside_detail': 'This game was recorded by the score keeper but is not in your collection yet.',
      'score_played_outside_title': 'Played outside collection',
      'score_add_to_collection': 'Add to collection',
      'score_added_to_collection': '{name} added to your collection.',
      'score_match_saved': 'Match saved to play history.',
      'score_share_live': 'Share live',
      'score_share_unsupported': 'Live sharing hosts a QR code from this device, so it works in the Android/iOS/desktop app on the same Wi-Fi. In the browser, open the match in the app to share it with people with or without the app.',
      'score_share_title': 'Live scoreboard',
      'score_share_desc': 'Everyone on the same Wi-Fi can scan the QR code or open the link in a browser to follow the score live, see the evolution chart and suggest their own points for you to review. No app or account needed.',
      'score_share_copy': 'Copy link',
      'score_share_copied': 'Link copied',
      'score_share_copy_failed': 'Could not copy the link',
      'score_share_stop': 'Stop sharing',
      'score_share_error': 'Could not start live sharing. Check that you are connected to a Wi-Fi network.',
      'score_share_page_live': 'Live',
      'score_share_page_finished': 'Match finished',
      'score_share_page_round': 'Round {round}',
      'score_share_page_winner': 'Winner',
      'score_share_page_target_reached': 'Target reached',
      'score_share_page_last_round': 'Last round',
      'score_share_page_history': 'Round history',
      'score_share_page_waiting': 'Waiting for the first round',
      'score_share_page_target': 'Target: {target}',
      'score_share_page_suggest_title': 'Suggest my points',
      'score_share_page_suggest_hint': 'Pick who you are and send your points for this round. The host approves, edits or rejects each suggestion — nothing counts until then.',
      'score_share_page_suggest_who': 'Who are you?',
      'score_share_page_suggest_points': 'Points this round',
      'score_share_page_suggest_send': 'Send suggestion',
      'score_share_page_suggest_sent':
          'Suggestion sent! The host reviews it before it counts.',
      'score_share_page_suggest_error':
          'Could not send. Check the points and try again.',
      'score_suggestions_title': 'Suggestions received',
      'score_suggestions_hint': 'Approved suggestions pre-fill the round entry; you can still change everything before launching.',
      'score_suggestion_approve': 'Approve',
      'score_suggestion_reject': 'Reject',
      'score_suggestion_edit_title': 'Edit suggestion',
      'score_suggested_points': 'Suggested: {points}',
      'score_join_title': 'Join a shared match',
      'score_join_hint': 'Paste the link or scan the QR code shown on the host device. Same Wi-Fi or hotspot.',
      'score_join_link': 'Share link',
      'score_join_scan': 'Scan QR code',
      'score_join_connect': 'Connect',
      'score_join_who': 'Who are you in this match?',
      'score_join_enter': 'Enter match',
      'score_join_error': 'Could not connect. Check the link and that both devices are on the same network.',
      'score_guest_role_viewer': 'Spectator',
      'score_guest_role_suggester': 'Can suggest',
      'score_guest_role_editor': 'Co-editor',
      'score_guest_you_are': 'You are {name} · {role}',
      'score_guest_host_decides': 'Only the host ends the match.',
      'score_guest_launch_round': 'Launch round',
      'score_guest_round_launched': 'Round launched!',
      'score_guest_stale_round':
          'That round was already launched. The board was updated.',
      'score_guest_revoked': 'The host removed your access to this match.',
      'score_guest_leave': 'Leave',
      'score_guest_save_copy': 'Save copy to my history',
      'score_guest_saved_copy': 'Copy saved to your history!',
      'score_guest_map_people': 'Match people on this device',
      'score_guest_import_new': 'Import as new person',
      'score_guests_title': 'Guests with the app',
      'score_guests_empty':
          'Nobody joined with the app yet. They scan the same QR code.',
      'score_guest_revoke': 'Revoke access',
      'score_share_desc_app': 'Guests can follow in the browser or join with the app by scanning this QR code. You choose who can suggest or co-edit; only you end the match.',
      'people': 'People',
      'people_desc': 'Profiles, wins and score history.',
      'wizard_step': 'Step {step} of {total}',
      'wizard_who_plays': 'Who is playing?',
      'wizard_game_mode': 'Which game, and how do you win?',
      'wizard_review': 'Review and start',
      'wizard_continue': 'Continue',
      'wizard_back': 'Back',
      'selected_count': '{count} selected',
      'add_person': 'Add person',
      'person_name': 'Name',
      'person_options': 'Person options',
      'manage_people': 'Manage people',
      'person_photo_title': 'Person avatar',
      'avatar_style_person': 'Avatar',
      'avatar_style_person_desc': 'Generated from the name, man or woman',
      'avatar_style_anime': 'Anime avatar',
      'avatar_style_anime_desc': 'Anime-style portrait generated from the name',
      'avatar_style_robohash': 'Robohash',
      'avatar_style_robohash_desc': 'Classic robot icon',
      'change_photo': 'Change photo',
      'random_icon': 'Random icon',
      'choose_from_gallery': 'Choose from gallery',
      'take_photo': 'Take photo',
      'remove_photo': 'Remove photo',
      'edit_name': 'Edit name',
      'remove_person': 'Remove from roster',
      'view_profile': 'View profile',
      'remove_person_title': 'Remove {name}?',
      'remove_person_body': '{name} will leave the roster and future matches. Past matches keep the name and results in the history.',
      'remove_person_owner_body': '{name} is marked as you, so the roster will be left without an owner. Past matches keep the name and results in the history.',
      'person_removed': '{name} removed from the roster.',
      'you_badge': 'you',
      'this_is_me': 'This is me',
      'this_is_me_desc': 'Only one person can be marked as you.',
      'and_word': 'and',
      'mode_target_card_title': 'Reach the target',
      'mode_target_card_desc': 'First to {target} points wins.',
      'mode_free_card_title': 'Free play',
      'mode_free_card_desc':
          'Play as many rounds as you like and finish whenever you want.',
      'review_summary_target': '{game} · {players} · first to {target}',
      'review_summary_free': '{game} · {players} · free play',
      'seat_order': 'Table order',
      'seat_order_hint': 'Drag to change the seating order.',
      'person_matches_wins': '{matches} matches · {wins} wins',
      'person_no_matches': 'No matches yet',
      'profile_matches': 'Matches',
      'profile_win_rate': 'Win rate',
      'profile_podiums': 'Podiums (top 3)',
      'profile_best_score': 'Best score',
      'profile_average': 'Average per match',
      'profile_streak': 'Current win streak',
      'profile_by_game': 'By game',
      'profile_history': 'History',
      'profile_empty': 'Has not played a scored match yet. Finish a match in the Score Keeper and the numbers will show up here.',
      'profile_game_line': '{matches} matches · {wins} wins · best {best}',
      'placement_label': '#{placement}',
      'points_label': '{points} pts',
      'last_config_applied': 'Last setup for this game applied.',
      'play_recorded': 'Played',
      'select_dice': 'Select your dice',
      'select_dice_desc': 'Tap to add a die, use the - button to remove one.',
      'no_dice_selected': 'No dice selected yet. Pick one above to start.',
      'your_pool': 'Your pool',
      'roll_result': 'Result',
      'roll': 'Roll',
      'roll_dice': 'ROLL THE DICE',
      'rolling': 'Rolling...',
      'total': 'Total',
      'shake_to_roll': 'Shake your phone to roll',
      'new_challenge': 'New Challenge',
      'min_players': 'Min players',
      'max_players': 'Max players',
      'remove_cover': 'Remove cover',
      'search_where_to_buy': 'Search where to buy',
      'add_to_wishlist': 'Add to wishlist',
      'already_on_wishlist': 'On your wishlist',
      'added_to_wishlist': 'added to your wishlist',
      'build_number': 'Build',
      'session_timer': 'Session timer',
      'session_start': 'Start',
      'session_pause': 'Pause',
      'session_reset': 'Reset',
      'session_finish': 'Finish',
      'session_saved': 'Session saved',
      'last_session': 'Last session',

      // Cover Search Screen
      'search_covers': 'Search Covers',
      'search_covers_hint': 'Type a game name...',
      'cover_search_no_results': 'No images found',
      'cover_search_no_results_desc': 'These free image sources have no photo for this game. Try a shorter name, or upload your own cover.',
      'cover_search_error': 'Could not reach the image search',
      'cover_search_error_desc':
          'Check your connection and try searching again.',
      'cover_search_busy': 'Too many searches',
      'cover_search_busy_desc': 'The image services asked us to slow down. Wait a moment and try again.',
      'cover_search_relaxed':
          'No match for the full name, showing results for \'{query}\'.',
      'open_source': 'Open source',
      'not_found_title': 'Page not found',
      'not_found_message': 'This page does not exist or was moved.',
      'back_to_collection': 'Back to collection',
      'startup_error_title': 'Could not start BoardPocket',
      'startup_error_message':
          'Something failed while preparing your collection. '
          'Your data was not changed. Try again.',
      'retry': 'Try again',
      'refresh': 'Refresh',
      'game_name': 'Game Name',
      'enter_game_name': 'Enter game name',
      'image_url': 'Image URL',
      'purchase_link': 'Purchase Link',
      'price': 'Price',
      'edit_wishlist_item': 'Edit Wishlist Item',
      'save_changes': 'Save Changes',
      'created_at': 'Created At',
      'please_enter_game_name': 'Please enter the game name',
      'please_enter_game_title': 'Please enter the game title',
      'invalid_url': 'Enter a valid link starting with http:// or https://',
      'invalid_price': 'Enter a valid price',
      'search_online': 'Search online',
      'upload_image': 'Upload Image',
      'added_on': 'Added on {date}',
      'could_not_open_link': 'Could not open the link',
      'reset': 'Reset',
      'start': 'Start',
      'play_again_label': 'Play Again',
      'cover_search_idle': 'Search for a cover',
      'cover_search_idle_desc': 'Type the game name above and pick a cover from the free image sources.',
      'ranking_game_subtitle': '{plays} • {percent}% win rate',
      'rank_first': '1st',
      'rank_second': '2nd',
      'rank_third': '3rd',
      'category_strategy': 'Strategy',
      'category_party': 'Party',
      'category_euro': 'Euro',
      'category_solo': 'Solo',
      'category_coop': 'Co-op',
      'category_abstract': 'Abstract',
      'category_family': 'Family',
      'category_none': 'No category',
      'catalog_title': 'Add from catalog',
      'catalog_subtitle':
          'Search the offline catalog and tap to add, already filled in.',
      'catalog_search_hint': 'Search the catalog...',
      'ludopedia_title': 'Ludopedia',
      'ludopedia_connected': 'Connected — search also checks Ludopedia',
      'ludopedia_not_connected':
          'Not connected — tap to paste your access token',
      'ludopedia_token_hint': 'access_token from your Ludopedia app',
      'ludopedia_token_help': 'Register an app at ludopedia.com.br/aplicativos and paste its access_token here. It stays only on this device and is never included in backups.',
      'ludopedia_clear_token': 'Remove token',
      'ludopedia_results': 'On Ludopedia',
      'ludopedia_searching': 'Searching Ludopedia...',
      'ludopedia_no_results': 'Nothing on Ludopedia for this search.',
      'ludopedia_unauthorized':
          'Ludopedia rejected the token (401). Check it in Settings.',
      'ludopedia_forbidden': 'Ludopedia denied access (403) for this token.',
      'ludopedia_network_error':
          'Could not reach Ludopedia. Check your connection.',
      'ludopedia_bad_response': 'Ludopedia answered in an unexpected format.',
      'integrations': 'Integrations',
      'integration_unavailable_web': 'Not available on the web version',
      'ludopedia_sync_title': 'Sync games with Ludopedia',
      'ludopedia_sync_desc':
          'Update covers, player count, play time and complexity of your games',
      'ludopedia_sync_needs_token': 'Connect Ludopedia to sync your games',
      'ludopedia_syncing': 'Syncing with Ludopedia...',
      'ludopedia_sync_progress': '{done}/{total} games checked',
      'ludopedia_sync_done':
          '{updated} updated · {notFound} not found · {failed} failed',
      'ludopedia_play_sync_title': 'Share plays with Ludopedia',
      'ludopedia_play_sync_desc':
          'Send recorded plays to Ludopedia automatically',
      'ludopedia_play_sync_needs_token':
          'Connect Ludopedia to share your plays',
      'catalog_no_results': 'No catalog game matches',
      'catalog_no_results_desc': 'Try another name, or register it manually.',
      'catalog_manual': "Didn't find it? Register manually",
      'catalog_already_added': 'Already in collection',
      'catalog_added': '{name} added to your collection',
      'catalog_load_error': 'Could not load the offline catalog.',
      'catalog_browse_hint': 'Suggestions from the catalog',
      'catalog_select_many': 'Select several',
      'catalog_add_selected': 'Add {count} games',
      'catalog_added_many': '{count} games added to your collection',
      'catalog_confirm_title': 'Add to your collection?',
      'catalog_confirm_body': 'Do you own this game?',
      'catalog_confirm_add': 'Add to collection',
      'play_history': 'Play history',
      'play_history_empty': 'No recorded plays yet.',
      'game_analysis_title': 'General analysis',
      'game_analysis_record': 'Wins x losses',
      'game_analysis_top_winners': 'Top winners at the table',
      'game_analysis_no_winners':
          'No finished scored matches with players yet.',
      'game_analysis_avg_time': 'Average play time',
      'game_analysis_total_time': 'Total play time',
      'game_analysis_time_none': '—',
      'play_won': 'Win',
      'play_lost': 'Loss',
      'play_delete_confirm': 'Remove this play from the history?',
      'play_removed': 'Play removed',
      'rules': 'Rules',
      'saving': 'Saving...',
      'tab_overview': 'Overview',
      'tab_plays': 'Plays',
      'tab_tutorial': 'Tutorial',
      'tab_ai': 'AI',
      'game_guide_title': 'Rules, tutorials and AI',
      'game_guide_tooltip': 'Rules, tutorials and AI',
      'score_preset_search': 'Search presets',
      'score_preset_count': '{shown} of {total}',
      'score_preset_none': 'No presets found.',
      'score_preset_icon': 'Preset icon',
      'score_preset_icon_title': 'Choose an icon',
      'session_result_title': 'How did it go?',
      'session_result_body': 'Session time: {time}. Count this play?',
      'dont_count': "Don't count",
      'no_rules': 'No rules saved for this game yet.',
      'tutorial_title': 'YouTube tutorials',
      'tutorial_desc': 'Watch how-to-play videos for {game}. Tap a video to open it in the YouTube app or in a browser tab.',
      'tutorial_loading': 'Loading videos...',
      'tutorial_unavailable':
          "Couldn't load videos right now. Try again or search on YouTube.",
      'tutorial_search_youtube': 'Search on YouTube',
      'ai_title': 'Learn with AI',
      'ai_desc': 'Ask an AI to explain how to play {game}. The prompt is copied and opened in the selected app or website.',
      'ai_prompt_label': 'Suggested prompt',
      'ai_prompt': 'I want to learn how to play {game}. Please explain the rules, the goal, how a turn works, and give me some tips for beginners. Answer in English.',
      'ai_copy_prompt': 'Copy prompt',
      'ai_installed_apps': 'Installed apps',
      'ai_checking_apps': 'Checking installed AI apps...',
      'ai_no_apps': 'None of these AI apps are installed on this device. You can open their websites instead:',
      'ai_open_websites': 'Open in a website',
      'ai_option_prefill': 'Opens with the prompt filled in',
      'ai_option_copy': 'Opens and copies the prompt to paste',
      'ai_prompt_copied': 'Prompt copied',
      'ai_copy_failed': 'Could not copy the prompt',
      'ai_prompt_copied_paste': 'Prompt copied — just paste it',
      'no_description': 'No description saved for this game yet.',
      'designer': 'Designer',
      'tab_collection': 'Collection',
      'tab_randomizer': 'Randomizer',
      'tab_wishlist': 'Wishlist',
      'tab_tools': 'Tools',
      'tab_score': 'Score',
      'score_history_title': 'Match history',
      'score_history_search': 'Search a match or game...',
      'score_history_empty':
          'No matches here yet. Finish a match and it shows up in this list.',
      'score_history_no_results': 'No match found for this search.',
      'score_history_all': 'All',
      'score_history_finished': 'Finished',
      'score_history_abandoned': 'Abandoned',
      'score_history_date_filter': 'Month/year',
      'score_history_game_filter': 'Game',
      'score_history_date_title': 'Filter by month/year',
      'score_history_game_title': 'Filter by game',
      'score_history_year': 'Year',
      'score_history_month': 'Month',
      'score_history_date_all': 'Any date',
      'score_history_year_all': 'All years',
      'score_history_month_all': 'All months',
      'score_history_clear_filters': 'Clear filters',
      'score_history_apply': 'Apply',
      'score_history_game_all': 'All games',
      'score_match_options': 'Match options',
      'score_latest_matches': 'Latest matches',
      'score_new_match': 'New match',
      'score_home_subtitle': 'Your matches and results',
      'score_help_tooltip': 'How the scoreboard works',
      'score_empty_title': 'Your table starts here',
      'score_empty_body': 'Keep score round by round, share the board with the table and relive every match in the history.',
      'score_how_title': 'How it works',
      'score_how_1': 'Pick the game and who is playing',
      'score_how_2': 'Enter the points each round',
      'score_how_3': 'Crown the winner and save it to history',
      'score_history_heading': 'History',
      'score_history_subtitle': 'All your matches',
      'score_see_all_f': 'See all',
      'score_in_progress': 'In progress',
      'score_round_of': 'Round {round} of {total}',
      'score_players_count': '{count} players',
      'score_ago_minutes': '{count} min ago',
      'score_ago_hours': '{count} h ago',
      'score_ago_days': '{count} d ago',
      'score_points_short': '{points} pts',
      'score_edit_game': 'Edit match game',
      'score_edit_game_hint': 'Fix the game this match was played with. History, ranking and profiles update right away.',
      'score_edit_game_free': 'Free-form title',
      'score_edit_game_collection': 'From the collection',
      'score_edit_game_saved': 'Match game updated',
      'score_edit_match': 'Edit match',
      'score_delete_match': 'Delete match',
      'score_delete_match_title': 'Delete this match?',
      'score_delete_match_body': 'The match leaves the history, profiles and ranking. This cannot be undone.',
      'score_delete_match_done': 'Match deleted',
      'score_edit_match_saved': 'Match updated',
      'score_match_date': 'Match date',
      'score_match_players': 'Players',
      'score_match_add_player': 'Add player',
      'score_match_round_points': 'Points per round',
      'score_match_audit': 'Edit history',
      'score_match_audit_empty': 'No corrections recorded for this match.',
      'score_match_edited': 'edited',
      'friends_games': "Friends' games",
      'friends_add_game': "Add friend's game",
      'friends_owner': "Whose game is it? (optional)",
      'friends_owner_hint': "e.g. Gabriel's",
      'friends_owned_by': 'Owned by {name}',
      'friends_empty': "No friends' games yet. Register a game that is not yours to play it on the score keeper.",
      'friends_already_played': 'Already played',
      'friends_never_played': 'Never played',
      'friends_all_owners': 'All owners',
      'tools': 'Tools',
      'tools_subtitle': 'Score keeper and wishlist, all in one place.',
      'wishlist_desc': 'Games you want to buy, with prices and store links.',
      'tab_settings': 'Settings',
      'filters': 'Filters',
      'what_to_play_now': 'What can we play now?',
      'up_to_complexity': 'Up to {n}',
      'not_played_for': 'Not played for',
      'months_count': '{n} months',
      'home_shelf': 'On the table today',
      'home_hero_title': 'How about a match of',
      'home_play_now': 'Play now',
      'home_never_played': '{n} never played',
      'home_dusty': '{n} dusty (3+ months)',
      'greeting_morning': 'Good morning,',
      'greeting_afternoon': 'Good afternoon,',
      'greeting_evening': 'Good evening,',
      'your_collection': 'Your collection',
      'games_on_shelf': '{n} games on the shelf',
      'games_on_shelf_one': '1 game on the shelf',
      'never_played_label': 'Never played',
      'dusty_label': 'Dusty\n3+ months',
      'play_now_subtitle': 'Let us find the perfect game for this table.',
      'people_count': '{n} people',
      'complexity_light': 'Light',
      'complexity_moderate': 'Moderate',
      'complexity_challenging': 'Challenging',
      'level_selected': 'Level {n} selected',
      'not_played_3_months': 'Not played for 3 months',
      'not_played_3_months_sub': 'Take what is forgotten off the shelf',
      'only_owned': 'Only games I already own',
      'only_owned_sub': 'In my collection',
      'play_now_tip': 'Tip: with {players} players and up to {minutes} min, we have {count} suggestions for you.',
      'show_games': 'Show games',
      'wishlist_saved': '{n} games saved to buy',
      'wishlist_saved_one': '1 game saved to buy',
      'up_to_price_200': 'Up to R\$ 200',
      'wishlist_total': 'List total',
      'wishlist_total_in': 'across {n} games',
      'wishlist_total_in_one': 'across 1 game',
      'grid_view': 'Grid view',
      'list_view': 'List view',
      'priority': 'Priority',
      'priority_high': 'High priority',
      'priority_normal': 'Normal priority',
      'priority_low': 'Low priority',
      'sort_priority': 'Priority',
      'players_at_table': 'Players at the table',
      'max_duration': 'Time available',
      'up_to_minutes': 'Up to {n} min',
      'shelf_state': 'Shelf',
      'recently_added': 'Recently added',
      'games_found': '{n} games',
      'ranking_desc': 'Plays, wins and your most played games',
      'recorded_win': 'Recorded win!',
      'recorded_loss': 'Recorded loss!',
      'played_recently': 'Played recently',
      'played_hour_ago': 'Played 1 hour ago',
      'played_hours_ago': 'Played {count} hours ago',
      'played_day_ago': 'Played 1 day ago',
      'played_days_ago': 'Played {count} days ago',
      'played_month_ago': 'Played 1 month ago',
      'played_months_ago': 'Played {count} months ago',
      'game_count_one': '{count} game',
      'game_count_many': '{count} games',
      'play_count_one': '{count} play',
      'play_count_many': '{count} plays',
      'player_one': 'player',
      'players_many': 'players',
      'players_up_to_one': 'Up to {count} player',
      'players_up_to_many': 'Up to {count} players',
      'play_time_per_player': '{time} per player',
      'play_time_per_session': '{time} per session',
      'catalog_add_selected_one': 'Add {count} game',
      'catalog_added_one': '{count} game added to your collection',
      'designer_traditional': 'Traditional',
      'finger_winner': 'Winner!',
      'remove_die': 'Remove d{sides}',
      'wishlist_long_press_hint': 'Long-press an item for store options',
      'default_user_name': 'User',
      'share_collection': 'Share collection',
      'share_card_title': 'My collection',
      'share_card_title_of': "{name}'s collection",
      'current_price': 'Current price',
      'target_price': 'Target price',
      'price_at_target': 'At target!',
      'sort_best_deal': 'Best deal',
      'price_history': 'Price history',
      'no_price_history': 'No price recorded yet.',
      'target_price_value': 'Target: {price}',
      'edit_user_name': 'Edit name',
      'user_name': 'Your name',
      'user_name_hint': 'How should we call you?',
      'clear': 'Clear',
      'tap_to_edit_name': 'Tap to edit your name',
      'games_label': 'Games',
      'share_button': 'Share',
      'share_text':
          'My BoardPocket collection: {games}, {plays} and {wins}! \u{1F3B2}',
      'share_copied_fallback':
          'Sharing is not available here, so we copied the text for you.',
      'share_empty_title': 'Nothing to share yet',
      'share_empty_desc':
          'Add a game to your collection first, then come back to share it.',
      'add_category': 'New category',
      'new_category_title': 'Create category',
      'category_name': 'Category name',
      'category_name_required': 'Enter a category name.',
      'friends_owner_suggestions': 'Suggestions from your friends',
      'tab_expansions': 'Expansions',
      'expansions_title': 'Expansions',
      'expansions_subtitle': 'Add-ons and expansions for this game.',
      'expansions_empty': 'No expansions yet.',
      'expansion_name': 'Expansion name',
      'expansion_notes': 'Notes (optional)',
      'add_expansion': 'Add expansion',
      'expansion_name_required': 'Enter the expansion name.',
      'delete_expansion_title': 'Delete expansion?',
      'delete_expansion_confirm': 'Remove "{name}" from this game?',
      'expansion_added': 'Expansion added.',
      'expansion_removed': 'Expansion removed.',
      'score_custom_step_title': 'Custom',
      'score_custom_step_subtitle':
          'Load a game preset or build your own scoring list.',
      'score_presets_title': 'Game presets',
      'score_customize_preset': 'Customize items',
      'score_save_preset': 'Save this preset for future games',
      'score_preset_name': 'Preset name',
      'score_preset_name_required': 'Enter a name for the preset.',
      'score_preset_saved': 'Preset saved: {name}',
      'score_base_scoring_title': 'Base scoring',
      'score_end_match_title': 'End match?',
      'score_end_match_body': '{name} is the only player left at the table. Record the match or remove it.',
      'score_end_match_body_none': 'No active players are left at the table. Record the match or remove it.',
      'score_end_match_register': 'Record match',
      'score_end_match_remove': 'Remove match',
      'expansion_owned': 'I own this expansion',
      'expansion_add_to_wishlist': 'Add to wishlist',
      'expansion_on_wishlist': 'On wishlist',
      'expansion_added_to_wishlist': 'Expansion added to wishlist.',
      'score_max_points': 'Maximum points',
      'score_card_entry_mode_title': 'Card entry',
      'score_card_entry_cards_only': 'Cards only',
      'score_card_entry_cards_input': 'Cards + typing',
      'score_card_entry_input_only': 'Typing only',
      'score_cards_tokens_title': 'Tap to add cards',
      'score_cards_clear': 'Clear',
      'score_cards_remove_last': 'Remove last',
      'score_select_items_hint': 'Tap an item to add one.',
      'score_item_increment': 'Add one',
      'score_item_decrement': 'Remove one',
      'score_share_result': 'Share result',
      'score_share_result_title': 'Share match',
      'score_share_tab_photo': 'Photo',
      'score_share_tab_video': 'Reel',
      'score_share_share_photo': 'Share photo',
      'score_share_share_video': 'Share video',
      'score_share_generating_video': 'Generating video {percent}%',
      'score_share_finalizing_video': 'Finalizing video...',
      'score_share_champion': 'Champion',
      'score_share_champions': 'Champions',
      'score_share_random_winner': 'Winner picked at random',
      'score_share_final_standings': 'Final score',
      'score_share_points_label': 'pts',
      'score_share_rounds_one': '{count} round',
      'score_share_rounds_many': '{count} rounds',
      'score_share_margin': 'won by {margin} points',
      'score_share_more_players': '+{count} players',
      'score_share_footer': 'Tracked with BoardPocket',
      'score_share_kicker': 'Match over',
      'score_share_video_cta': 'Score your game night with BoardPocket',
      'score_share_caption': '\u{1F3C6} {winner} won {game} with {score} points! #BoardPocket \u{1F3B2}',
      'score_share_caption_tie': '\u{1F3C6} Tie at the top: {winners} with {score} points in {game}! #BoardPocket \u{1F3B2}',
      'score_share_caption_random': '\u{1F3B2} {winner} won {game} with {score} points after a random draw! #BoardPocket',
      'scan_barcode': 'Scan barcode',
      'barcode_title': 'Scan the box barcode',
      'barcode_hint': 'Point the camera at the barcode on the game box.',
      'barcode_manual_label': 'Or type the code',
      'barcode_manual_hint': 'EAN-13 or UPC-A code',
      'barcode_manual_button': 'Search code',
      'barcode_invalid':
          'That code does not look valid. Check the digits and try again.',
      'barcode_permission_denied':
          'Camera permission denied. You can type the code below instead.',
      'barcode_camera_unavailable': 'The camera is not available here. You can type the code below instead.',
      'barcode_searching': 'Looking up the code...',
      'barcode_found': 'Found: {name}',
      'barcode_not_found': 'We could not identify that code ({code}). Search the catalog or register it manually.',
      'schedule_title': 'Schedule a match',
      'schedule_new': 'Schedule match',
      'schedule_upcoming': 'Upcoming matches',
      'schedule_empty': 'No matches scheduled. Plan the next game night!',
      'schedule_game_optional': 'Game (optional)',
      'schedule_date': 'Date',
      'schedule_time': 'Time',
      'schedule_duration': 'Duration',
      'schedule_duration_min': '{min} min',
      'schedule_location': 'Place',
      'schedule_location_hint': 'e.g. My place',
      'schedule_notes': 'Notes',
      'schedule_guests': 'Guests',
      'schedule_save': 'Save schedule',
      'schedule_share_calendar': 'Add to calendar (.ics)',
      'schedule_share_text': 'Share invite',
      'schedule_start_now': 'Start match',
      'schedule_delete': 'Delete schedule',
      'schedule_when': 'When',
      'schedule_where': 'Where',
      'schedule_who': 'Who',
      'schedule_invite_title': 'Game night: {game}',
      'schedule_no_game': 'Game night',
      'schedule_converted': 'Match started',
      'schedule_duration_free': 'Free',
      'schedule_duration_field_hint':
          'Suggested {min} min — leave empty for free time',
      'schedule_share_whatsapp': 'WhatsApp',
      'schedule_share_telegram': 'Telegram',
      'schedule_share_more': 'More apps',
      'schedule_options_hint': 'Tap for options',
      'person_pick_hint': 'Select or search a person',
      'person_use_name': 'Use "{name}"',
      'person_no_players': 'No people registered yet. Type a name to continue.',
      'loan_days_one': '{days} day',
      'loan_days_many': '{days} days',
      'loan_category': 'On loan',
      'loan_ribbon': 'ON LOAN',
      'loan_lend': 'Lend game',
      'loan_return': 'Mark returned',
      'loan_to': 'Lent to',
      'loan_borrower': 'Who borrowed it?',
      'loan_borrower_hint': 'Name',
      'loan_borrower_search_hint': 'Search a person or type a name',
      'loan_borrower_free_name': 'No match — the typed name is used as-is.',
      'detail_actions': 'Game options',
      'loan_date': 'Loan date',
      'loan_description': 'Description (optional)',
      'loan_description_hint': 'e.g. With expansion, no sleeves',
      'loan_save': 'Save loan',
      'loan_active_since': 'With {name} since {date}',
      'loan_history': 'Loan history',
      'loan_returned_on': 'Returned on {date}',
      'loan_empty_category': 'No games on loan right now.',
      'former_category': 'Used to own',
      'former_register_exit': 'Register exit (sold/donated)',
      'former_kind': 'What happened?',
      'former_kind_sold': 'Sold',
      'former_kind_donated': 'Donated',
      'former_kind_other': 'Other',
      'former_date': 'Exit date',
      'former_amount': 'Amount (optional)',
      'former_save': 'Save exit',
      'former_back': 'Back to my collection',
      'former_since': '{kind} on {date}',
      'former_history': 'Exit history',
      'former_empty_category': 'No games you used to own yet.',
      'former_note': 'Stays in your history, outside the shelf count.',
      'timer_mode_title': 'Match clock',
      'timer_mode_none': 'No timer',
      'timer_mode_total': 'Total time',
      'timer_mode_turn': 'Per turn',
      'timer_turn_budget': 'Time per turn',
      'timer_custom_seconds': 'Custom (seconds)',
      'timer_turn_of': '{name}\'s turn',
      'timer_pass_turn': 'Pass turn',
      'timer_pause': 'Pause',
      'timer_resume': 'Resume',
      'timer_overtime': 'Time up!',
      'timer_avg_turn': 'Avg turn {time}',
      'timer_seconds_short': '{s}s',
      'photos_title': 'Table photos',
      'photos_add': 'Add photo',
      'photos_gallery': 'Gallery',
      'photos_camera': 'Camera',
      'photos_local_note': 'Photos stay only on this device.',
      'photos_delete': 'Delete photo',
      'photos_empty': 'No photos of this match yet.',
      'barcode_register_manually': 'Register manually',
      'loan_edit': 'Edit loan',
      'loan_delete': 'Delete loan',
      'loan_delete_title': 'Delete this loan record?',
      'loan_delete_body':
          'The record leaves the loan history. This cannot be undone.',
      'loan_returned_toggle': 'Already returned',
      'loan_return_date': 'Return date',
      'former_edit': 'Edit exit',
      'former_delete': 'Delete exit',
      'former_delete_title': 'Delete this exit record?',
      'former_delete_body':
          'The record leaves the exit history. The game stays as it is.',
      'category_search_hint': 'Search category',
      'category_pick_title': 'Choose a category',
      'complexity_value': '{value} of 5',
      'complexity_hint': 'Drag the bar: 0 is the lightest, 5 the heaviest.',
      'acquired_at': 'Acquired on',
      'acquired_at_hint': 'When it joined your shelf',
      'acquired_clear': 'Clear date',
      'purchase_price': 'Price paid (optional)',
      'purchase_price_hint': 'e.g. 199,90',
      'ludopedia_sync_game': 'Sync with Ludopedia',
      'ludopedia_sync_game_hint': 'Update cover, players, time, complexity, category and description from Ludopedia.',
      'ludopedia_sync_no_token': 'Add your Ludopedia token in Settings > Integrations to sync this game.',
      'ludopedia_sync_web':
          'Ludopedia sync is not available in the web version.',
      'ludopedia_sync_game_done':
          'Game updated from Ludopedia. Save to keep it.',
      'ludopedia_sync_not_found': 'No match found on Ludopedia for this title.',
      'ludopedia_sync_error':
          'Could not sync with Ludopedia. Check the token and connection.',
      'stats_title': 'Statistics',
      'stats_desc': 'H-index, cost per play, dusty games and rivalries',
      'stats_summary': 'Collection summary',
      'stats_shelf_games': 'Games on the shelf',
      'stats_total_plays': 'Recorded plays',
      'stats_played_games': 'Games played at least once',
      'stats_never_played': 'Never played',
      'stats_avg_complexity': 'Average complexity',
      'stats_invested': 'Invested (with price)',
      'stats_h_index': 'Collection H-index',
      'stats_h_index_desc': '{n} games played at least {n} times each.',
      'stats_h_index_empty': 'Play your games to build the H-index.',
      'stats_cost_per_play': 'Cost per play',
      'stats_cost_per_play_empty':
          'Add the price paid when editing a game to see its cost per play.',
      'stats_cost_line': '{price} ÷ {plays} plays',
      'stats_stale': 'Dusty games',
      'stats_stale_desc': 'On the shelf, no play for a while.',
      'stats_stale_days': '{days} days without playing',
      'stats_stale_never': 'Never played',
      'stats_stale_empty': 'Nothing dusty here. Nice table!',
      'stats_rivalries': 'Head-to-head rivalries',
      'stats_rivalries_empty':
          'Finish matches with the same people to see rivalries.',
      'stats_rivalry_line':
          '{a} {winsA} × {winsB} {b} · {matches} matches together',
      'stats_last_played': 'Last played {date}',
      'detail_acquired': 'In your collection since {date}',
      'detail_cost_per_play': '{price} per play',
    },
    'pt': {
      'app_name': 'BoardPocket',
      'settings': 'Configurações',
      'appearance': 'Aparência',
      'dark_mode': 'Modo Escuro',
      'theme': 'Tema',
      'theme_system': 'Sistema',
      'theme_light': 'Claro',
      'theme_dark': 'Escuro',
      'select_theme': 'Selecionar tema',
      'language': 'Idioma',
      'english_us': 'Inglês (EUA)',
      'portuguese': 'Português',
      'spanish': 'Espanhol',
      'data_backup': 'Dados e Backup',
      'catalog': 'Catálogo de Jogos',
      'catalog_desc': 'Versão {version} do catálogo. Atualização é manual: nada baixa em background.',
      'catalog_check': 'Verificar atualizações',
      'catalog_up_to_date': 'Catálogo já está na versão mais recente.',
      'catalog_available': 'Versão {version} disponível: +{added} novos, {updated} corrigidos, {deleted} removidos ({kb} KB).',
      'catalog_update_now': 'Atualizar agora',
      'catalog_not_now': 'Agora não',
      'catalog_updated': 'Catálogo atualizado para a versão {version}.',
      'catalog_update_failed':
          'Não foi possível atualizar o catálogo. Nada foi alterado.',
      'catalog_needs_app':
          'Um catálogo mais novo exige uma versão mais nova do app.',
      'onb_title_1': 'Sua coleção, suas partidas',
      'onb_body_1': 'Cadastre seus jogos de tabuleiro, registre cada partida e veja quem está ganhando na sua mesa.',
      'onb_title_2': 'Placar e sorteadores',
      'onb_body_2': 'Placar rodada a rodada, dados, sorteio de primeiro jogador e mais, prontos pra noite de jogos.',
      'onb_title_3': 'Wishlist e rankings',
      'onb_body_3':
          'Guarde os jogos que você quer e faça o ranking dos que já tem.',
      'onb_next': 'Próximo',
      'onb_skip': 'Pular',
      'onb_enter': 'Entrar',
      'onb_title_4': 'Integração com a Ludopedia',
      'onb_body_4': 'Conecte seu access token da Ludopedia nos Ajustes para trazer capa, jogadores, tempo e complexidade dos seus jogos.',
      'onb_name_label': 'Seu nome (opcional)',
      'catalog_base_title': 'Base completa do catálogo',
      'catalog_base_body': 'Baixe a base completa pra buscar, ver descrição e regras de {games} jogos mesmo sem internet. {size}, uma vez só. Recomendamos Wi-Fi.',
      'catalog_base_download': 'Baixar agora',
      'catalog_base_later': 'Depois',
      'catalog_base_downloading': 'Baixando a base...',
      'catalog_base_done':
          'Base completa baixada. As regras já estão disponíveis offline.',
      'catalog_base_failed':
          'Não foi possível baixar a base. Nada foi alterado; tente de novo.',
      'catalog_base_no_connection':
          'Sem conexão com a internet. Verifique sua rede e tente de novo.',
      'catalog_base_timeout':
          'O download demorou demais. Verifique sua conexão e tente de novo.',
      'catalog_base_cancelled': 'Download cancelado. Nada foi alterado.',
      'catalog_base_unavailable': 'A base completa ainda não foi publicada. Busca e capas seguem funcionando; tente mais tarde.',
      'catalog_base_migrations_failed': 'Base baixada, mas a atualização do catálogo falhou. Tente atualizar em Configurações.',
      'catalog_state_missing': 'Base completa não baixada. Busca e capas funcionam offline; descrição e regras precisam do download.',
      'catalog_state_ready':
          'Base completa baixada: versão {version}, {size} neste aparelho.',
      'catalog_state_outdated': 'Há um catálogo mais novo disponível.',
      'catalog_base_delete': 'Apagar base baixada',
      'catalog_base_delete_confirm': 'Apagar a base baixada? Busca e capas seguem funcionando; descrição e regras vão precisar de um novo download.',
      'catalog_base_deleted': 'Base baixada apagada.',
      'catalog_invite_body':
          'Baixe a base completa pra ver descrição e regras offline.',
      'upgrade_notice_title': 'A base de jogos agora é um download',
      'upgrade_notice_body': 'Pra manter o app leve e o catálogo sempre atualizado, a base completa ({size}) agora é baixada separadamente, uma vez só. Sua coleção está intacta e a busca segue funcionando enquanto isso.',
      'settings_help': 'Ajuda',
      'settings_help_desc': 'Ver o tutorial de boas-vindas de novo',
      'export_import_desc':
          'Exporte ou importe sua coleção inteira como arquivo JSON.',
      'export_json': 'Exportar JSON',
      'import_json': 'Importar JSON',
      'about': 'Sobre',
      'version': 'Versão',
      'privacy_policy': 'Política de Privacidade',
      'collection': 'Coleção',
      'wishlist': 'Lista de Desejos',
      'randomizer': 'Sorteador',
      'name_draw': 'Sorteio de Nomes',
      'finger_picker': 'Escolha por Toque',
      'challenge': 'Desafio',
      'add_game': 'Adicionar jogo',
      'edit_game': 'Editar Jogo',
      'title': 'Título',
      'players': 'Jogadores',
      'time': 'Tempo',
      'category': 'Categoria',
      'complexity': 'Complexidade',
      'description': 'Descrição',
      'save': 'Salvar',
      'cancel': 'Cancelar',
      'delete': 'Excluir',
      'edit': 'Editar',
      'buy': 'Comprar',
      'confirm_delete': 'Confirmar Exclusão',
      'delete_game_confirm': 'Tem certeza que deseja excluir este jogo?',
      'delete_named_confirm': 'Tem certeza que deseja excluir "{name}"?',
      'total_plays': 'Total de Partidas',
      'win_rate': 'Taxa de Vitória',
      'last_played': 'Última Partida',
      'never': 'Nunca',
      'board_games_collector': 'Colecionador de Jogos',
      'search_games': 'Buscar jogos...',
      'no_games_found': 'Nenhum jogo encontrado',
      'start_collection': 'Comece sua coleção adicionando um jogo',
      'backup_exported': 'Backup exportado com sucesso!',
      'backup_imported': 'Backup importado com sucesso!',
      'error_exporting': 'Erro ao exportar backup',
      'error_importing': 'Erro ao importar backup',
      'save_error': 'Não foi possível salvar. Tente novamente.',
      'delete_error': 'Não foi possível excluir. Tente novamente.',
      'load_error': 'Algo deu errado ao carregar.',
      'game_not_found': 'Jogo não encontrado',
      'try_again': 'Tentar novamente',
      'go_back': 'Voltar',
      'import_cancelled': 'Importação cancelada',
      'import_confirm_title': 'Substituir todos os dados?',
      'import_confirm_body': 'Este backup tem {games} jogos, {plays} partidas, {wishlist} itens na wishlist e {players} jogadores. Importar substitui tudo que está no app hoje.',
      'invalid_backup': 'Esse arquivo não é um backup válido do BoardPocket.',
      'select_language': 'Selecionar Idioma',
      'no_games_yet': 'Nenhum jogo ainda',
      'tap_to_add_first_game': 'Toque em + para adicionar seu primeiro jogo',
      'your_wishlist_is_empty': 'Sua lista de desejos está vazia',
      'add_games_you_want': 'Adicione jogos que você deseja comprar',
      'all': 'Todos',
      'collection_counter': '{games} jogos \u2022 {plays} partidas',
      'recently_played': 'Jogados recentemente',
      'your_games': 'Seus jogos',
      'see_all': 'Ver tudo',
      'sort_by': 'Ordenar por',
      'sort_recent': 'Mais recentes',
      'sort_name': 'Nome',
      'sort_most_played': 'Mais jogados',
      'sort_complexity': 'Complexidade',
      'add_another_game': 'Adicionar outro jogo',
      'expand_collection': 'Expanda sua coleção',
      'plays_count': '{count} partidas',
      'wins_percent': '{percent}% vitórias',
      'win_count_one': '{count} vitória',
      'win_count_many': '{count} vitórias',
      'show_more_days': 'Mostrar mais dias',
      'no_results_title': 'Nenhum jogo corresponde',
      'no_results_subtitle': 'Tente outra busca ou limpe os filtros.',
      'clear_filters': 'Limpar filtros',
      'game_night': 'Noite de Jogos',
      'choose_your_fate': 'Escolha seu destino',
      'who_starts': 'Quem começa o jogo? Escolha um método abaixo.',
      'finger_picker_desc': 'Todos coloquem um dedo na tela.',
      'name_draw_desc': 'Selecione aleatoriamente dos seus grupos.',
      'challenges_desc': 'Mini-jogos para decidir o vencedor.',
      'randomly_select_player': 'Selecionar jogador aleatoriamente',
      'enter_player_name': 'Digite o nome do jogador...',
      'no_players_yet': 'Nenhum jogador ainda',
      'add_players_to_start': 'Adicione jogadores para começar o sorteio',
      'drawing': 'Sorteando...',
      'draw_winner': 'SORTEAR VENCEDOR',
      'the_winner_is': 'O VENCEDOR É',
      'draw_again': 'SORTEAR NOVAMENTE',
      'tap_to_close': 'Toque em qualquer lugar para fechar',
      'add_players': 'Adicionar jogadores',
      'session_other_game': 'Há uma sessão de outro jogo em andamento. Começar aqui descarta ela.',
      'game_master': 'Mestre do Jogo',
      'first_player_decider': 'DECIDIR PRIMEIRO JOGADOR',
      'shuffle_challenge': 'DESAFIO EMBARALHADO',
      'winner_takes_lead': 'O vencedor começa',
      'new_board_game': 'Novo Jogo de Tabuleiro',
      'upload_cover': 'Enviar Capa em Alta Resolução',
      'game_title': 'Título do Jogo',
      'enter_game_title': 'Digite o título do jogo',
      'play_time': 'Tempo de Jogo',
      'add_to_collection': 'Adicionar à Coleção',
      'light': 'Leve',
      'medium': 'Médio',
      'heavy': 'Pesado',
      'expert': 'Especialista',
      'never_played': 'Nunca jogado',
      'add_play_session': 'Adicionar uma sessão de jogo',
      'won': 'Ganhou',
      'lost': 'Perdeu',
      'days_ago': 'dias atrás',
      'weeks_ago': 'semanas atrás',
      'months_ago': 'meses atrás',
      'today': 'hoje',
      'yesterday': 'ontem',
      'fingers_count': 'dedos',
      'finger': 'dedo',
      'fingers': 'dedos',
      'tap_to_add_fingers': 'Toque na tela para adicionar dedos',
      'add_more_fingers_or_start': 'Adicione mais dedos ou inicie',
      'start_selection': 'INICIAR SELEÇÃO',
      'selecting': 'Selecionando...',
      'clear_all': 'Limpar tudo',
      'keep_fingers_pressed': 'Mantenha os dedos pressionados!',
      'finger_number_won': 'Dedo # venceu!',
      'play_again': 'JOGAR NOVAMENTE',
      'add_at_least_two_fingers': 'Adicione pelo menos 2 dedos!',
      'seconds': 'SEGUNDOS',
      'winner_selected': 'Vencedor Selecionado!',
      'random_game_picker': 'Jogo Aleatório',
      'pick_random_game': 'SORTEAR JOGO',
      'pick_again': 'SORTEAR NOVAMENTE',
      'no_games_to_pick': 'Nenhum jogo para sortear',
      'add_games_to_use_picker':
          'Adicione jogos à sua coleção para usar o sorteador',
      'tap_to_pick_game': 'Toque o botão para sortear um jogo aleatório',
      'game_available': 'jogo disponível',
      'games_available': 'jogos disponíveis',
      'tap_card_to_view_details': 'Toque no card para ver detalhes do jogo',
      'random_game_picker_desc': 'Deixe o destino escolher seu próximo jogo.',
      'ranking': 'Ranking',
      'statistics': 'Estatísticas',
      'games_ranking': 'Ranking de Jogos',
      'add_games_to_see_ranking': 'Adicione jogos para ver o ranking',
      'no_games_played_yet': 'Nenhum jogo jogado ainda',
      'wins_vs_losses': 'Vitórias vs Derrotas',
      'wins': 'Vitórias',
      'losses': 'Derrotas',
      'no_plays_recorded': 'Nenhuma partida registrada',
      'most_played_games': 'Jogos Mais Jogados',
      'game': 'Jogo',
      'plays': 'Partidas',
      'win_rate_short': 'Vitória %',
      'performance_overview': 'Desempenho',
      'highlights': 'Destaques',
      'games_played': 'Jogos jogados',
      'average_plays_per_game': 'Média de partidas por jogo',
      'neutral_plays': 'Partidas neutras',
      'best_win_streak': 'Melhor sequência de vitórias',
      'current_streak': 'Sequência atual',
      'play_time_total': 'Tempo jogado',
      'average_session_time': 'Sessão média',
      'most_played_game': 'Jogo mais jogado',
      'best_win_rate_game': 'Melhor taxa de vitórias (3+ partidas)',
      'top_category': 'Categoria mais jogada',
      'category_breakdown': 'Por categoria',
      'activity': 'Atividade',
      'activity_last_days': 'Últimos {days} dias',
      'activity_summary': '{plays} nos últimos {days} dias',
      'loss_count_one': '{count} derrota',
      'loss_count_many': '{count} derrotas',
      'last_played_on': 'Última partida em {date}',

      // Dice Roller Screen
      'dice_roller': 'Rolador de Dados',
      'dice_roller_desc': 'Escolha seus dados e role.',
      'score_keeper': 'Placar',
      'score_keeper_desc': 'Some pontos rodada a rodada.',
      'score_new': 'Nova partida com placar',
      'start_match': 'Iniciar partida',
      'score_game_title': 'Título do jogo',
      'score_default_game_title': 'Jogo de tabuleiro',
      'score_players': 'Jogadores',
      'score_add_player': 'Adicionar jogador',
      'score_target': 'Alvo',
      'score_free': 'Livre',
      'score_start': 'Começar',
      'score_round': 'Rodada {round}',
      'score_add_round': 'Lançar rodada',
      'score_points': 'Pontos',
      'score_remaining': 'faltam {points}',
      'score_undo': 'Desfazer rodada',
      'score_finish': 'Encerrar partida',
      'score_abandon': 'Abandonar partida',
      'score_winner': 'Vencedor',
      'score_rematch': 'Revanche',
      'score_resume': 'Partida em andamento',
      'active_filters': 'Filtros ativos',
      'back_to_score_home': 'Voltar ao Placar',
      'score_resume_action': 'Retomar partida',
      'score_table_summary': 'Resumo da mesa',
      'score_matches_count': '{n} partidas jogadas',
      'score_most_wins': 'Mais vitórias: {name} ({n})',
      'score_min_players': 'Escolha pelo menos 2 jogadores',
      'score_game_search': 'Busque na coleção ou digite o nome do jogo',
      'score_suggest_game': 'Sugerir jogo',
      'score_suggestions': 'Sugestões',
      'score_no_collection_games': 'Nenhum jogo cadastrado. Digite o nome ou adicione jogos à coleção para ver sugestões.',
      'score_invalid_target': 'Informe uma meta maior que 0',
      'score_invalid_points': 'Informe um número válido para cada jogador',
      'score_current_total': 'Atual: {points}',
      'score_total_after': 'Total: {total}',
      'score_target_reached_title': '{players} chegou à maior pontuação!',
      'score_target_reached_body': '{players} alcançou {score} pontos. Encerre o jogo ou continue para definir as demais posições.',
      'score_end_game': 'Encerrar jogo',
      'score_continue_for_second': 'Continuar para definir o 2º lugar',
      'score_tie_title': 'Empate no objetivo!',
      'score_tie_body': '{players} empataram com {score} pontos. Escolha como decidir a partida.',
      'score_tie_random_winner': 'Sortear um vencedor',
      'score_tie_continue_leaders': 'Continuar só com os empatados',
      'score_tie_end_tied': 'Encerrar empatados',
      'score_tie_random_chosen': '{name} foi sorteado vencedor!',
      'score_tie_continued': 'Desafio continua entre {players}.',
      'score_target_reached_banner': 'Meta atingida. Encerre o jogo ou continue para definir as demais posições.',
      'score_board_tab': 'Placar',
      'score_analysis_tab': 'Análise por rodada',
      'score_analysis_title': 'Análise rodada a rodada',
      'score_analysis_subtitle': 'Curva de pontuação acumulada por jogador',
      'score_replay_title': 'Replay da partida',
      'score_replay_round': 'Rodada {round} de {total}',
      'score_replay_start': 'Início',
      'score_replay_final': 'Final',
      'score_replay_restart': 'Assistir de novo',
      'score_replay_play': 'Reproduzir',
      'score_replay_pause': 'Pausar',
      'score_analysis_empty':
          'Lance uma rodada para ver as curvas de pontuação.',
      'score_analysis_section_evolution': 'Evolução',
      'score_analysis_section_stats': 'Estatísticas',
      'score_analysis_stats_overview': 'Visão da partida',
      'score_analysis_stats_players': 'Desempenho por jogador',
      'score_analysis_rounds': 'Rodadas',
      'score_analysis_final_margin': 'Margem final',
      'score_analysis_best_round': 'Melhor rodada',
      'score_analysis_most_led': 'Mais na liderança',
      'score_analysis_longest_streak': 'Maior sequência',
      'score_analysis_avg_table': 'Média por jogador/rodada',
      'score_analysis_rounds_led': '{count} de {total} rodadas',
      'score_analysis_streak': '{count} seguidas',
      'score_analysis_avg_round': 'Média por rodada',
      'score_analysis_round_wins': 'Rodadas vencidas',
      'score_analysis_std_dev': 'Desvio padrão',
      'score_analysis_player_rounds_led': 'Rodadas na liderança',
      'score_analysis_best_streak': 'Melhor sequência',
      'score_analysis_win_rate': '{percent}% das rodadas',
      'score_analysis_insights': 'Leitura da partida',
      'score_analysis_leader_gap': '{name} lidera por {gap}',
      'score_analysis_tied_lead': 'Empate na liderança',
      'score_analysis_lead_changes': 'Trocas de liderança',
      'score_analysis_comeback': '{name} virou de {gap} atrás',
      'score_analysis_hottest': '{name} esquentou ({avg}/rodada nas últimas)',
      'score_analysis_projection':
          '{name} chega ao alvo em ~{rounds} rodadas nesse ritmo',
      'score_analysis_gap_leader': '-{gap} do líder',
      'score_analysis_leading': 'Liderando',
      'score_analysis_recent': 'Últimas 3 rodadas',
      'score_analysis_trend': 'Tendência',
      'score_analysis_consistency': 'Consistência',
      'score_analysis_zero_rounds': 'Rodadas zeradas',
      'score_analysis_worst_round': 'Pior rodada',
      'score_analysis_share': 'Fatia dos pontos',
      'score_analysis_to_target': 'Faltam pro alvo',
      'score_analysis_projected': '~{rounds} rodadas nesse ritmo',
      'score_analysis_zero_players': 'Zerados: {names}',
      'score_analysis_rounds_left': 'Faltam {count} rodadas',
      'score_analysis_stats_general': 'Geral',
      'score_analysis_stats_by_player': 'Por jogador',
      'score_analysis_points_share': 'Distribuição de pontos',
      'score_analysis_round_summary': 'Rodada a rodada',
      'score_analysis_round_leader': 'Líder: {names} ({total})',
      'score_analysis_round_blank': 'Nenhum ponto marcado',
      'score_analysis_player_history': 'Histórico por rodada',
      'score_analysis_round_chip':
          'R{round}: {points} · {total} pts · #{position}',
      'score_round_best': 'Melhor: {players}',
      'score_final_standings': 'Classificação final',
      'score_rule': 'Pontuação',
      'score_rule_standard': 'Maior pontuação vence',
      'score_rule_standard_desc':
          'Soma pontos a cada rodada; vence quem tiver o maior total.',
      'score_rule_lowest': 'Menor pontuação vence',
      'score_rule_lowest_desc':
          'Soma pontos a cada rodada; vence quem tiver o menor total.',
      'score_rule_catan': 'Catan',
      'score_rule_catan_desc': 'Conte aldeias, cidades, cartas de Ponto e os bônus de maior estrada e maior exército.',
      'score_rule_cards': 'Flip 7',
      'score_rule_cards_desc': 'Declare as cartas da rodada (ex.: 3, 5, 12, +4, x2). A pontuação soma automaticamente: ×N multiplica e ÷N divide as cartas de número, +N/-N entram depois e sete números únicos somam 15. Também dá para digitar uma fórmula personalizada. O Treze Sortudo é declarado 13! e pode ficar ao lado de um 13 comum.',
      'score_rule_custom': 'Personalizado',
      'score_rule_custom_desc': 'Defina seus próprios itens de pontuação com quantos pontos cada unidade vale e informe as quantidades a cada rodada. Serve para Ticket to Ride, Carcassonne e muitos outros jogos.',
      'score_track_time_title': 'Contar tempo da partida',
      'score_track_time_desc': 'Conta do início ao fim. Desligue para não exibir o cronômetro nem registrar a duração.',
      'score_judge_title': 'Juiz da mesa',
      'score_judge_desc':
          'Opcional. O juiz não joga nem pontua; só o nome fica registrado.',
      'score_judge_field': 'Nome do juiz (opcional)',
      'score_judge_hint': 'Quem está cuidando da mesa?',
      'score_judge_label': 'Juiz: {name}',
      'score_duration': 'Duração',
      'score_withdraw': 'Desistir',
      'score_withdraw_title': 'Marcar desistência?',
      'score_withdraw_body': '{name} saiu da partida? Os pontos já lançados ficam salvos e não entra mais nas próximas rodadas.',
      'score_withdrew': 'Desistiu',
      'score_withdraw_done': '{name} desistiu da partida',
      'score_groups_title': 'Times / grupos',
      'score_groups_desc': 'Divida os jogadores em grupos. O total do grupo é a soma dos participantes.',
      'score_groups_count': 'Grupos: {count}',
      'score_groups_add': 'Adicionar grupo',
      'score_groups_remove': 'Remover grupo',
      'score_groups_need_two':
          'Distribua os jogadores em pelo menos dois grupos para começar.',
      'score_group_label': 'Grupo {index}',
      'score_group_round_preview': 'Grupo nesta rodada: {points}',
      'score_custom_categories': 'Itens de pontuação',
      'score_custom_add': 'Adicionar item',
      'score_custom_edit': 'Editar item',
      'score_custom_name': 'Nome',
      'score_custom_points_per_unit': 'Pontos por unidade',
      'score_custom_points_hint': 'ex.: 2, ou -1 para penalidade',
      'score_custom_required': 'Adicione pelo menos um item de pontuação para a regra personalizada.',
      'score_custom_empty':
          'Nenhum item ainda. Adicione os seus ou carregue um modelo pronto.',
      'score_custom_name_required': 'Informe um nome para o item de pontuação.',
      'score_custom_points_invalid': 'Informe uma quantidade de pontos válida (inteiro diferente de zero).',
      'score_custom_unit_points': '× {points} pts',
      'score_templates_title': 'Modelos prontos',
      'score_template_ticket': 'Ticket to Ride',
      'score_template_carcassonne': 'Carcassonne',
      'score_ttr_route_1': 'Rotas de 1 vagão',
      'score_ttr_route_2': 'Rotas de 2 vagões',
      'score_ttr_route_3': 'Rotas de 3 vagões',
      'score_ttr_route_4': 'Rotas de 4 vagões',
      'score_ttr_route_5': 'Rotas de 5 vagões',
      'score_ttr_route_6': 'Rotas de 6 vagões',
      'score_ttr_destinations':
          'Bilhetes de destino concluídos (soma dos pontos)',
      'score_ttr_incomplete':
          'Bilhetes de destino não concluídos (soma dos pontos)',
      'score_ttr_longest': 'Bônus de maior rota',
      'score_carc_city_done': 'Cidades concluídas (peças + escudos)',
      'score_carc_city_open': 'Cidades incompletas no fim (peças + escudos)',
      'score_carc_road': 'Estradas (peças)',
      'score_carc_monastery_done': 'Mosteiros concluídos',
      'score_carc_monastery_open': 'Mosteiros incompletos (1 ponto cada)',
      'score_carc_monastery_neighbors':
          'Peças ao redor de mosteiros incompletos',
      'score_carc_fields': 'Campos (cidades concluídas adjacentes)',
      'score_share_page_group': 'Grupo',
      'score_cards_label': 'Cartas',
      'score_cards_hint': '3, 5, 12, +4, x2',
      'score_cards_invalid': 'Use números de carta e operadores separados por vírgula ou espaço (ex.: 3, 5, 12, +4, x2, ÷3).',
      'score_cards_bust': 'Estourou',
      'card_scan': 'Reconhecer cartas pela foto',
      'card_scan_title': 'Cartas reconhecidas',
      'card_scan_total': 'Pontos sugeridos: {points}',
      'card_scan_apply': 'Usar sugestão',
      'card_scan_retry': 'Tentar outra foto',
      'card_scan_no_cards': 'Nenhuma carta numerada reconhecida. Tente uma foto mais nítida e bem iluminada.',
      'card_scan_error': 'Não foi possível ler a foto. Tente novamente.',
      'card_scan_unavailable':
          'O reconhecimento de cartas está disponível no Android e iOS.',
      'card_scan_card_points': '{card} = {points} pts',
      'card_scan_double': '{card} multiplica as cartas de número',
      'card_scan_flip7_bonus': 'Sete números únicos: +15 de bônus Flip 7',
      'card_scan_remove_card': 'Remover esta carta',
      'card_scan_divide': '{card} divide as cartas de número',
      'card_scan_formula_title': 'Como deve ser o cálculo?',
      'card_scan_formula_standard': 'Operadores só nos números',
      'card_scan_formula_modifiers_first': 'Modificadores antes de ×N/÷N',
      'card_scan_formula_everything': 'Tudo antes de ×N/÷N',
      'card_scan_round_down': 'arredondar para baixo',
      'card_scan_round_up': 'arredondar para cima',
      'card_scan_custom_formula': 'Fórmula personalizada',
      'card_scan_custom_hint': 'ex.: (3+5) × 2 - 4',
      'card_scan_custom_invalid':
          'Fórmula inválida. Use números, + - × ÷ e parênteses.',
      'card_scan_photo': 'Foto',
      'card_scan_cards_title': 'Cartas identificadas',
      'card_scan_manual_hint':
          'Adicione ou ajuste as cartas e a fórmula abaixo.',
      'card_scan_add_card': 'Adicionar carta',
      'card_scan_add': 'Adicionar',
      'card_scan_card_value': 'Valor',
      'card_scan_card_type': 'Tipo de carta',
      'card_scan_change_type': 'Alterar tipo de carta',
      'card_scan_increase_value': 'Aumentar valor',
      'card_scan_decrease_value': 'Diminuir valor',
      'card_scan_kind_number': 'Carta de número',
      'card_scan_kind_positive': 'Modificador positivo (+N)',
      'card_scan_kind_negative': 'Modificador negativo (−N)',
      'card_scan_kind_multiply': 'Multiplicador (×N)',
      'card_scan_kind_divide': 'Divisor (÷N)',
      'card_scan_kind_lucky': 'Sortudo (13!)',
      'card_scan_quick_title': 'Cálculo rápido',
      'card_scan_quick_add': 'Somar',
      'card_scan_quick_subtract': 'Subtrair',
      'card_scan_quick_multiply': 'Multiplicar',
      'card_scan_quick_divide': 'Dividir',
      'card_scan_reset_formula': 'Usar fórmula das cartas',
      'score_calculator': 'Calculadora',
      'score_calculator_title': 'Calculadora rápida',
      'score_calculator_basic': 'Básica',
      'score_calculator_advanced': 'Avançada',
      'score_calculator_formula': 'Fórmula',
      'score_calculator_hint_basic': 'ex.: 10+5-3',
      'score_calculator_hint_advanced': 'ex.: (10+5)×2-10%',
      'score_calculator_invalid': 'Fórmula inválida',
      'score_calculator_result': '= {value}',
      'score_calculator_apply': 'Aplicar',
      'score_calculator_clear': 'Limpar',
      'score_calculator_backspace': 'Apagar',
      'score_calculator_close': 'Fechar calculadora',
      'score_calculator_basic_hint': '1+1=2, depois +1=3 (total em sequência)',
      'score_calculator_advanced_hint': 'ex.: (10+5)×2−10% ou 200×30% = 60',
      'score_calculator_percent_hint': 'Use um valor base: 100×30% = 30',
      'score_calculator_help': 'Como a calculadora funciona',
      'score_calculator_help_title': 'Como a calculadora funciona',
      'score_calculator_help_basic_title': 'Modo básico',
      'score_calculator_help_basic': 'Só + e −. Pressione = para manter o resultado e continuar a sequência: 1+1=2, depois +1=3, +1=4.',
      'score_calculator_help_advanced_title': 'Modo avançado',
      'score_calculator_help_advanced':
          'Digite ou toque fórmulas com +, −, ×, ÷, parênteses e %.',
      'score_calculator_help_percent_title': 'Como funciona a porcentagem',
      'score_calculator_help_percent_intro': 'O % usa o valor anterior:',
      'score_calculator_help_percent_multiply': '200 × 30% = 60 (30% de 200)',
      'score_calculator_help_percent_add': '100 + 30% = 130 (soma 30% de 100)',
      'score_calculator_help_percent_subtract':
          '100 − 30% = 70 (tira 30% de 100)',
      'score_calculator_help_percent_alone':
          '30% sozinho é 0,3 e arredonda para 0 — sempre use um valor base.',
      'score_calculator_help_close': 'Entendi',
      'score_rule_from_game': 'Regra de pontuação do jogo selecionado.',
      'score_cat_settlement': 'Aldeias',
      'score_cat_city': 'Cidades',
      'score_cat_vp_card': 'Cartas de Ponto',
      'score_cat_longest_road': 'Maior estrada',
      'score_cat_largest_army': 'Maior exército',
      'score_round_preview': 'Nesta rodada: {points}',
      'score_outside_collection': 'Fora da coleção',
      'score_outside_hint': 'Não está na coleção? O jogo será salvo em jogos jogados ao encerrar a partida.',
      'score_outside_detail': 'Este jogo foi registrado pelo placar, mas ainda não está na sua coleção.',
      'score_played_outside_title': 'Jogados fora da coleção',
      'score_add_to_collection': 'Adicionar à coleção',
      'score_added_to_collection': '{name} adicionado à coleção.',
      'score_match_saved': 'Partida salva no histórico.',
      'score_share_live': 'Compartilhar ao vivo',
      'score_share_unsupported': 'O compartilhamento ao vivo gera um QR code a partir deste aparelho, então funciona no app Android/iOS/desktop no mesmo Wi-Fi. No navegador, abra a partida no app para compartilhar com pessoas com ou sem o app.',
      'score_share_title': 'Placar ao vivo',
      'score_share_desc': 'Quem estiver no mesmo Wi-Fi pode escanear o QR Code ou abrir o link no navegador para acompanhar o placar ao vivo, ver o gráfico de evolução e sugerir os próprios pontos para você revisar. Não precisa de app nem conta.',
      'score_share_copy': 'Copiar link',
      'score_share_copied': 'Link copiado',
      'score_share_copy_failed': 'Não foi possível copiar o link',
      'score_share_stop': 'Parar compartilhamento',
      'score_share_error': 'Não foi possível iniciar o compartilhamento ao vivo. Verifique se está conectado a uma rede Wi-Fi.',
      'score_share_page_live': 'Ao vivo',
      'score_share_page_finished': 'Partida encerrada',
      'score_share_page_round': 'Rodada {round}',
      'score_share_page_winner': 'Vencedor',
      'score_share_page_target_reached': 'Meta atingida',
      'score_share_page_last_round': 'Última rodada',
      'score_share_page_history': 'Histórico de rodadas',
      'score_share_page_waiting': 'Aguardando a primeira rodada',
      'score_share_page_target': 'Meta: {target}',
      'score_share_page_suggest_title': 'Sugerir meus pontos',
      'score_share_page_suggest_hint': 'Escolha quem é você e envie seus pontos desta rodada. O anfitrião aprova, edita ou recusa cada sugestão — nada conta até lá.',
      'score_share_page_suggest_who': 'Quem é você?',
      'score_share_page_suggest_points': 'Pontos nesta rodada',
      'score_share_page_suggest_send': 'Enviar sugestão',
      'score_share_page_suggest_sent':
          'Sugestão enviada! O anfitrião revisa antes de contar.',
      'score_share_page_suggest_error':
          'Não foi possível enviar. Confira os pontos e tente de novo.',
      'score_suggestions_title': 'Sugestões recebidas',
      'score_suggestions_hint': 'Sugestões aprovadas preenchem o lançamento da rodada; você ainda pode mudar tudo antes de lançar.',
      'score_suggestion_approve': 'Aprovar',
      'score_suggestion_reject': 'Recusar',
      'score_suggestion_edit_title': 'Editar sugestão',
      'score_suggested_points': 'Sugerido: {points}',
      'score_join_title': 'Entrar numa partida compartilhada',
      'score_join_hint': 'Cole o link ou escaneie o QR code mostrado no aparelho do anfitrião. Mesmo Wi-Fi ou hotspot.',
      'score_join_link': 'Link do compartilhamento',
      'score_join_scan': 'Escanear QR code',
      'score_join_connect': 'Conectar',
      'score_join_who': 'Quem é você nesta partida?',
      'score_join_enter': 'Entrar na partida',
      'score_join_error': 'Não foi possível conectar. Confira o link e se os dois aparelhos estão na mesma rede.',
      'score_guest_role_viewer': 'Espectador',
      'score_guest_role_suggester': 'Pode sugerir',
      'score_guest_role_editor': 'Co-editor',
      'score_guest_you_are': 'Você é {name} · {role}',
      'score_guest_host_decides': 'Só o anfitrião encerra a partida.',
      'score_guest_launch_round': 'Lançar rodada',
      'score_guest_round_launched': 'Rodada lançada!',
      'score_guest_stale_round':
          'Essa rodada já foi lançada. O placar foi atualizado.',
      'score_guest_revoked': 'O anfitrião removeu seu acesso a esta partida.',
      'score_guest_leave': 'Sair',
      'score_guest_save_copy': 'Salvar cópia no meu histórico',
      'score_guest_saved_copy': 'Cópia salva no seu histórico!',
      'score_guest_map_people': 'Relacionar pessoas neste aparelho',
      'score_guest_import_new': 'Importar como pessoa nova',
      'score_guests_title': 'Convidados com o app',
      'score_guests_empty':
          'Ninguém entrou com o app ainda. É só escanear o mesmo QR code.',
      'score_guest_revoke': 'Revogar acesso',
      'score_share_desc_app': 'Os convidados acompanham no navegador ou entram com o app escaneando este QR code. Você escolhe quem sugere ou co-edita; só você encerra a partida.',
      'people': 'Pessoas',
      'people_desc': 'Perfis, vitórias e histórico do placar.',
      'wizard_step': 'Passo {step} de {total}',
      'wizard_who_plays': 'Quem joga?',
      'wizard_game_mode': 'Qual jogo e como ganha?',
      'wizard_review': 'Conferir e começar',
      'wizard_continue': 'Continuar',
      'wizard_back': 'Voltar',
      'selected_count': '{count} selecionados',
      'add_person': 'Adicionar pessoa',
      'person_name': 'Nome',
      'person_options': 'Opções da pessoa',
      'manage_people': 'Gerenciar pessoas',
      'person_photo_title': 'Avatar da pessoa',
      'avatar_style_person': 'Avatar',
      'avatar_style_person_desc': 'Gerado pelo nome, homem ou mulher',
      'avatar_style_anime': 'Avatar de anime',
      'avatar_style_anime_desc': 'Retrato em estilo anime gerado pelo nome',
      'avatar_style_robohash': 'Robohash',
      'avatar_style_robohash_desc': 'Ícone clássico de robô',
      'change_photo': 'Alterar foto',
      'random_icon': 'Ícone aleatório',
      'choose_from_gallery': 'Escolher da galeria',
      'take_photo': 'Tirar foto',
      'remove_photo': 'Remover foto',
      'edit_name': 'Editar nome',
      'remove_person': 'Remover do cadastro',
      'view_profile': 'Ver perfil',
      'remove_person_title': 'Remover {name}?',
      'remove_person_body': '{name} sai do cadastro e das próximas partidas. As partidas passadas mantêm o nome e os resultados no histórico.',
      'remove_person_owner_body': '{name} está marcado como você, então o cadastro fica sem dono. As partidas passadas mantêm o nome e os resultados no histórico.',
      'person_removed': '{name} removido do cadastro.',
      'you_badge': 'você',
      'this_is_me': 'Sou eu',
      'this_is_me_desc': 'Só uma pessoa pode estar marcada como você.',
      'and_word': 'e',
      'mode_target_card_title': 'Chegar ao alvo',
      'mode_target_card_desc': 'Quem chegar a {target} pontos primeiro vence.',
      'mode_free_card_title': 'Livre',
      'mode_free_card_desc':
          'Jogue quantas rodadas quiser e encerre quando quiser.',
      'review_summary_target': '{game} · {players} · primeiro a {target}',
      'review_summary_free': '{game} · {players} · jogo livre',
      'seat_order': 'Ordem da mesa',
      'seat_order_hint': 'Arraste para mudar a ordem de quem senta onde.',
      'person_matches_wins': '{matches} partidas · {wins} vitórias',
      'person_no_matches': 'Ainda sem partidas',
      'profile_matches': 'Partidas',
      'profile_win_rate': 'Aproveitamento',
      'profile_podiums': 'Pódios (top 3)',
      'profile_best_score': 'Maior pontuação',
      'profile_average': 'Média por partida',
      'profile_streak': 'Sequência atual de vitórias',
      'profile_by_game': 'Por jogo',
      'profile_history': 'Histórico',
      'profile_empty': 'Ainda não jogou nenhuma partida com placar. Encerre uma partida no Placar e os números aparecem aqui.',
      'profile_game_line':
          '{matches} partidas · {wins} vitórias · recorde {best}',
      'placement_label': '{placement}º lugar',
      'points_label': '{points} pts',
      'last_config_applied': 'Última configuração deste jogo aplicada.',
      'play_recorded': 'Jogado',
      'select_dice': 'Selecione seus dados',
      'select_dice_desc':
          'Toque para adicionar um dado, use o botão - para remover.',
      'no_dice_selected':
          'Nenhum dado selecionado. Escolha um acima para começar.',
      'your_pool': 'Seus dados',
      'roll_result': 'Resultado',
      'roll': 'Rolagem',
      'roll_dice': 'ROLAR OS DADOS',
      'rolling': 'Rolando...',
      'total': 'Total',
      'shake_to_roll': 'Balance o celular para rolar',
      'new_challenge': 'NOVO DESAFIO',
      'min_players': 'Mín. jogadores',
      'max_players': 'Máx. jogadores',
      'remove_cover': 'Remover capa',
      'search_where_to_buy': 'Buscar onde comprar',
      'add_to_wishlist': 'Adicionar à wishlist',
      'already_on_wishlist': 'Já está na wishlist',
      'added_to_wishlist': 'adicionado à sua wishlist',
      'build_number': 'Build',
      'session_timer': 'Cronômetro',
      'session_start': 'Iniciar',
      'session_pause': 'Pausar',
      'session_reset': 'Zerar',
      'session_finish': 'Finalizar',
      'session_saved': 'Sessão salva',
      'last_session': 'Última sessão',

      // Cover Search Screen
      'search_covers': 'Buscar Capas',
      'search_covers_hint': 'Digite o nome do jogo...',
      'cover_search_no_results': 'Nenhuma imagem encontrada',
      'cover_search_no_results_desc': 'Essas imagens gratuitas não têm foto deste jogo. Tente um nome mais curto ou envie sua própria capa.',
      'cover_search_error': 'Não foi possível buscar as imagens',
      'cover_search_error_desc':
          'Verifique sua conexão e tente buscar novamente.',
      'cover_search_busy': 'Buscas demais',
      'cover_search_busy_desc': 'Os serviços de imagem pediram para desacelerar. Aguarde um momento e tente de novo.',
      'cover_search_relaxed': 'Nada encontrado para o nome completo. Mostrando resultados para \'{query}\'.',
      'open_source': 'Abrir fonte',
      'not_found_title': 'Página não encontrada',
      'not_found_message': 'Esta página não existe ou foi movida.',
      'back_to_collection': 'Voltar para a coleção',
      'startup_error_title': 'Não foi possível iniciar o BoardPocket',
      'startup_error_message':
          'Algo falhou ao preparar sua coleção. '
          'Seus dados não foram alterados. Tente de novo.',
      'retry': 'Tentar novamente',
      'refresh': 'Atualizar',
      'game_name': 'Nome do Jogo',
      'enter_game_name': 'Digite o nome do jogo',
      'image_url': 'URL da Imagem',
      'purchase_link': 'Link de Compra',
      'price': 'Preço',
      'edit_wishlist_item': 'Editar Item da Wishlist',
      'save_changes': 'Salvar Alterações',
      'created_at': 'Criado em',
      'please_enter_game_name': 'Digite o nome do jogo',
      'please_enter_game_title': 'Digite o título do jogo',
      'invalid_url': 'Digite um link válido começando com http:// ou https://',
      'invalid_price': 'Digite um preço válido',
      'search_online': 'Buscar online',
      'upload_image': 'Enviar Imagem',
      'added_on': 'Adicionado em {date}',
      'could_not_open_link': 'Não foi possível abrir o link',
      'reset': 'Reiniciar',
      'start': 'Iniciar',
      'play_again_label': 'Jogar de novo',
      'cover_search_idle': 'Busque uma capa',
      'cover_search_idle_desc': 'Digite o nome do jogo acima e escolha uma capa das fontes gratuitas de imagem.',
      'ranking_game_subtitle': '{plays} • {percent}% de vitórias',
      'rank_first': '1º',
      'rank_second': '2º',
      'rank_third': '3º',
      'category_strategy': 'Estratégia',
      'category_party': 'Festa',
      'category_euro': 'Euro',
      'category_solo': 'Solo',
      'category_coop': 'Cooperativo',
      'category_abstract': 'Abstrato',
      'category_family': 'Família',
      'category_none': 'Sem categoria',
      'catalog_title': 'Adicionar do catálogo',
      'catalog_subtitle':
          'Busque no catálogo offline e toque para adicionar, já preenchido.',
      'catalog_search_hint': 'Buscar no catálogo...',
      'ludopedia_title': 'Ludopedia',
      'ludopedia_connected': 'Conectado — a busca também consulta a Ludopedia',
      'ludopedia_not_connected':
          'Não conectado — toque para colar seu access token',
      'ludopedia_token_hint': 'access_token do seu aplicativo na Ludopedia',
      'ludopedia_token_help': 'Cadastre um aplicativo em ludopedia.com.br/aplicativos e cole o access_token aqui. Ele fica só neste aparelho e nunca entra nos backups.',
      'ludopedia_clear_token': 'Remover token',
      'ludopedia_results': 'Na Ludopedia',
      'ludopedia_searching': 'Buscando na Ludopedia...',
      'ludopedia_no_results': 'Nada na Ludopedia para essa busca.',
      'ludopedia_unauthorized':
          'A Ludopedia rejeitou o token (401). Confira nos Ajustes.',
      'ludopedia_forbidden':
          'A Ludopedia negou o acesso (403) para esse token.',
      'ludopedia_network_error':
          'Não deu para falar com a Ludopedia. Confira a conexão.',
      'ludopedia_bad_response': 'A Ludopedia respondeu num formato inesperado.',
      'integrations': 'Integrações',
      'integration_unavailable_web': 'Indisponível na versão web',
      'ludopedia_sync_title': 'Sincronizar jogos com a Ludopedia',
      'ludopedia_sync_desc':
          'Atualize capa, jogadores, tempo e complexidade dos seus jogos',
      'ludopedia_sync_needs_token':
          'Conecte a Ludopedia para sincronizar seus jogos',
      'ludopedia_syncing': 'Sincronizando com a Ludopedia...',
      'ludopedia_sync_progress': '{done}/{total} jogos verificados',
      'ludopedia_sync_done': '{updated} atualizados · {notFound} não encontrados · {failed} falharam',
      'ludopedia_play_sync_title': 'Compartilhar partidas com a Ludopedia',
      'ludopedia_play_sync_desc':
          'Enviar partidas registradas para a Ludopedia automaticamente',
      'ludopedia_play_sync_needs_token':
          'Conecte a Ludopedia para compartilhar suas partidas',
      'catalog_no_results': 'Nenhum jogo do catálogo encontrado',
      'catalog_no_results_desc': 'Tente outro nome ou cadastre manualmente.',
      'catalog_manual': 'Não achou? Cadastre manualmente',
      'catalog_already_added': 'Já está na coleção',
      'catalog_added': '{name} adicionado à sua coleção',
      'catalog_load_error': 'Não foi possível carregar o catálogo offline.',
      'catalog_browse_hint': 'Sugestões do catálogo',
      'catalog_select_many': 'Selecionar vários',
      'catalog_add_selected': 'Adicionar {count} jogos',
      'catalog_added_many': '{count} jogos adicionados à sua coleção',
      'catalog_confirm_title': 'Adicionar à sua coleção?',
      'catalog_confirm_body': 'Você tem este jogo?',
      'catalog_confirm_add': 'Adicionar à coleção',
      'play_history': 'Histórico de partidas',
      'play_history_empty': 'Nenhuma partida registrada ainda.',
      'game_analysis_title': 'Análise geral',
      'game_analysis_record': 'Partidas ganhas x perdidas',
      'game_analysis_top_winners': 'Maiores ganhadores da mesa',
      'game_analysis_no_winners':
          'Nenhuma partida finalizada com jogadores ainda.',
      'game_analysis_avg_time': 'Tempo médio jogado',
      'game_analysis_total_time': 'Tempo total jogado',
      'game_analysis_time_none': '—',
      'play_won': 'Vitória',
      'play_lost': 'Derrota',
      'play_delete_confirm': 'Remover esta partida do histórico?',
      'play_removed': 'Partida removida',
      'rules': 'Regras',
      'saving': 'Salvando...',
      'tab_overview': 'Geral',
      'tab_plays': 'Partidas',
      'tab_tutorial': 'Tutorial',
      'tab_ai': 'IA',
      'game_guide_title': 'Regras, tutoriais e IA',
      'game_guide_tooltip': 'Regras, tutoriais e IA',
      'score_preset_search': 'Buscar presets',
      'score_preset_count': '{shown} de {total}',
      'score_preset_none': 'Nenhum preset encontrado.',
      'score_preset_icon': 'Ícone do preset',
      'score_preset_icon_title': 'Escolha um ícone',
      'session_result_title': 'Como foi a partida?',
      'session_result_body': 'Tempo da sessão: {time}. Computar esta partida?',
      'dont_count': 'Não computar',
      'no_rules': 'Nenhuma regra salva para este jogo ainda.',
      'tutorial_title': 'Tutoriais no YouTube',
      'tutorial_desc': 'Veja vídeos de como jogar {game}. Toque em um vídeo para abrir no app do YouTube ou em uma aba do navegador.',
      'tutorial_loading': 'Carregando vídeos...',
      'tutorial_unavailable': 'Não foi possível carregar os vídeos agora. Tente novamente ou busque no YouTube.',
      'tutorial_search_youtube': 'Buscar no YouTube',
      'ai_title': 'Aprenda com IA',
      'ai_desc': 'Peça a uma IA para explicar como jogar {game}. O prompt é copiado e aberto no app ou site escolhido.',
      'ai_prompt_label': 'Pergunta sugerida',
      'ai_prompt': 'Quero aprender a jogar {game}. Pode me explicar as regras, o objetivo, como funciona um turno e me dar algumas dicas para iniciantes? Responda em português.',
      'ai_copy_prompt': 'Copiar prompt',
      'ai_installed_apps': 'Apps instalados',
      'ai_checking_apps': 'Verificando apps de IA instalados...',
      'ai_no_apps': 'Nenhum desses apps de IA está instalado neste aparelho. Você pode abrir os sites:',
      'ai_open_websites': 'Abrir no site',
      'ai_option_prefill': 'Abre com o prompt preenchido',
      'ai_option_copy': 'Abre e copia o prompt para colar',
      'ai_prompt_copied': 'Prompt copiado',
      'ai_copy_failed': 'Não foi possível copiar o prompt',
      'ai_prompt_copied_paste': 'Prompt copiado — é só colar',
      'no_description': 'Nenhuma descrição salva para este jogo ainda.',
      'designer': 'Designer',
      'tab_collection': 'Coleção',
      'tab_randomizer': 'Sorteador',
      'tab_wishlist': 'Lista de Desejos',
      'tab_tools': 'Ferramentas',
      'tab_score': 'Placar',
      'score_history_title': 'Histórico de partidas',
      'score_history_search': 'Buscar partida ou jogo...',
      'score_history_empty': 'Nenhuma partida por aqui ainda. Encerre uma partida e ela aparece nesta lista.',
      'score_history_no_results': 'Nenhuma partida encontrada para essa busca.',
      'score_history_all': 'Todas',
      'score_history_finished': 'Finalizadas',
      'score_history_abandoned': 'Abandonadas',
      'score_history_date_filter': 'Mês/ano',
      'score_history_game_filter': 'Jogo',
      'score_history_date_title': 'Filtrar por mês/ano',
      'score_history_game_title': 'Filtrar por jogo',
      'score_history_year': 'Ano',
      'score_history_month': 'Mês',
      'score_history_date_all': 'Qualquer data',
      'score_history_year_all': 'Todos os anos',
      'score_history_month_all': 'Todos os meses',
      'score_history_clear_filters': 'Limpar filtros',
      'score_history_apply': 'Aplicar',
      'score_history_game_all': 'Todos os jogos',
      'score_match_options': 'Opções da partida',
      'score_latest_matches': 'Últimas partidas',
      'score_new_match': 'Nova partida',
      'score_home_subtitle': 'Suas partidas e resultados',
      'score_help_tooltip': 'Como funciona o placar',
      'score_empty_title': 'Sua mesa começa aqui',
      'score_empty_body': 'Marque os pontos rodada a rodada, compartilhe o placar com a mesa e reviva cada partida no histórico.',
      'score_how_title': 'Como funciona',
      'score_how_1': 'Escolha o jogo e quem vai jogar',
      'score_how_2': 'Lance os pontos de cada rodada',
      'score_how_3': 'Coroa o vencedor e guarda no histórico',
      'score_history_heading': 'Histórico',
      'score_history_subtitle': 'Todas as suas partidas',
      'score_see_all_f': 'Ver todas',
      'score_in_progress': 'Em andamento',
      'score_round_of': 'Rodada {round} de {total}',
      'score_players_count': '{count} jogadores',
      'score_ago_minutes': 'há {count} min',
      'score_ago_hours': 'há {count} h',
      'score_ago_days': 'há {count} d',
      'score_points_short': '{points} pts',
      'score_edit_game': 'Editar jogo da partida',
      'score_edit_game_hint': 'Corrija o jogo que representou esta partida. Histórico, ranking e perfis atualizam na hora.',
      'score_edit_game_free': 'Título livre',
      'score_edit_game_collection': 'Da coleção',
      'score_edit_game_saved': 'Jogo da partida atualizado',
      'score_edit_match': 'Editar partida',
      'score_delete_match': 'Excluir partida',
      'score_delete_match_title': 'Excluir esta partida?',
      'score_delete_match_body': 'A partida sai do histórico, dos perfis e do ranking. Não dá para desfazer.',
      'score_delete_match_done': 'Partida excluída',
      'score_edit_match_saved': 'Partida atualizada',
      'score_match_date': 'Data da partida',
      'score_match_players': 'Jogadores',
      'score_match_add_player': 'Adicionar jogador',
      'score_match_round_points': 'Pontos por rodada',
      'score_match_audit': 'Histórico de edições',
      'score_match_audit_empty': 'Nenhuma correção registrada nesta partida.',
      'score_match_edited': 'editada',
      'friends_games': 'De amigos',
      'friends_add_game': 'Jogo de amigo',
      'friends_owner': 'De quem é o jogo? (opcional)',
      'friends_owner_hint': 'ex.: do Gabriel',
      'friends_owned_by': 'Do {name}',
      'friends_empty': 'Nenhum jogo de amigo ainda. Cadastre um jogo que não é seu para jogar no placar.',
      'friends_already_played': 'Já joguei',
      'friends_never_played': 'Nunca joguei',
      'friends_all_owners': 'Todos os donos',
      'tools': 'Ferramentas',
      'tools_subtitle': 'Placar e lista de desejos, tudo em um só lugar.',
      'wishlist_desc':
          'Jogos que você quer comprar, com preços e links de lojas.',
      'tab_settings': 'Ajustes',
      'filters': 'Filtros',
      'what_to_play_now': 'O que jogar agora?',
      'up_to_complexity': 'Até {n}',
      'not_played_for': 'Sem jogar há',
      'months_count': '{n} meses',
      'home_shelf': 'Na mesa hoje',
      'home_hero_title': 'Que tal uma partida de',
      'home_play_now': 'Jogar agora',
      'home_never_played': '{n} nunca jogados',
      'home_dusty': '{n} empoeirados (3+ meses)',
      'greeting_morning': 'Bom dia,',
      'greeting_afternoon': 'Boa tarde,',
      'greeting_evening': 'Boa noite,',
      'your_collection': 'Sua coleção',
      'games_on_shelf': '{n} jogos na estante',
      'games_on_shelf_one': '1 jogo na estante',
      'never_played_label': 'Nunca jogados',
      'dusty_label': 'Empoeirados\n3+ meses',
      'play_now_subtitle': 'Vamos encontrar o jogo perfeito para esta mesa.',
      'people_count': '{n} pessoas',
      'complexity_light': 'Leve',
      'complexity_moderate': 'Moderado',
      'complexity_challenging': 'Desafiador',
      'level_selected': 'Nível {n} selecionado',
      'not_played_3_months': 'Não jogado há 3 meses',
      'not_played_3_months_sub': 'Tirar da prateleira o que está esquecido',
      'only_owned': 'Somente jogos que eu já tenho',
      'only_owned_sub': 'Na minha coleção',
      'play_now_tip': 'Dica: com {players} jogadores e até {minutes} min, temos {count} sugestões para você.',
      'show_games': 'Mostrar jogos',
      'wishlist_saved': '{n} jogos salvos para comprar',
      'wishlist_saved_one': '1 jogo salvo para comprar',
      'up_to_price_200': 'Até R\$ 200',
      'wishlist_total': 'Total da lista',
      'wishlist_total_in': 'em {n} jogos',
      'wishlist_total_in_one': 'em 1 jogo',
      'grid_view': 'Grade',
      'list_view': 'Lista',
      'priority': 'Prioridade',
      'priority_high': 'Prioridade alta',
      'priority_normal': 'Prioridade normal',
      'priority_low': 'Prioridade baixa',
      'sort_priority': 'Prioridade',
      'players_at_table': 'Jogadores na mesa',
      'max_duration': 'Tempo disponível',
      'up_to_minutes': 'Até {n} min',
      'shelf_state': 'Estante',
      'recently_added': 'Adicionados recentemente',
      'games_found': '{n} jogos',
      'ranking_desc': 'Partidas, vitórias e seus jogos mais jogados',
      'recorded_win': 'Vitória registrada!',
      'recorded_loss': 'Derrota registrada!',
      'played_recently': 'Jogou recentemente',
      'played_hour_ago': 'Jogou há 1 hora',
      'played_hours_ago': 'Jogou há {count} horas',
      'played_day_ago': 'Jogou há 1 dia',
      'played_days_ago': 'Jogou há {count} dias',
      'played_month_ago': 'Jogou há 1 mês',
      'played_months_ago': 'Jogou há {count} meses',
      'game_count_one': '{count} jogo',
      'game_count_many': '{count} jogos',
      'play_count_one': '{count} partida',
      'play_count_many': '{count} partidas',
      'player_one': 'jogador',
      'players_many': 'jogadores',
      'players_up_to_one': 'Até {count} jogador',
      'players_up_to_many': 'Até {count} jogadores',
      'play_time_per_player': '{time} por jogador',
      'play_time_per_session': '{time} por sessão',
      'catalog_add_selected_one': 'Adicionar {count} jogo',
      'catalog_added_one': '{count} jogo adicionado à sua coleção',
      'designer_traditional': 'Tradicional',
      'finger_winner': 'Vencedor!',
      'remove_die': 'Remover d{sides}',
      'wishlist_long_press_hint': 'Segure um item para ver opções de lojas',
      'default_user_name': 'Usuário',
      'share_collection': 'Compartilhar coleção',
      'share_card_title': 'Minha coleção',
      'share_card_title_of': 'Coleção de {name}',
      'current_price': 'Preço atual',
      'target_price': 'Preço-alvo',
      'price_at_target': 'No alvo!',
      'sort_best_deal': 'Melhor desconto',
      'price_history': 'Histórico de preços',
      'no_price_history': 'Nenhum preço registrado ainda.',
      'target_price_value': 'Alvo: {price}',
      'edit_user_name': 'Editar nome',
      'user_name': 'Seu nome',
      'user_name_hint': 'Como devemos te chamar?',
      'clear': 'Limpar',
      'tap_to_edit_name': 'Toque para editar seu nome',
      'games_label': 'Jogos',
      'share_button': 'Compartilhar',
      'share_text':
          'Minha coleção no BoardPocket: {games}, {plays} e {wins}! \u{1F3B2}',
      'share_copied_fallback': 'Compartilhar não está disponível aqui, então copiamos o texto para você.',
      'share_empty_title': 'Nada para compartilhar ainda',
      'share_empty_desc':
          'Adicione um jogo à sua coleção primeiro e volte para compartilhar.',
      'add_category': 'Nova categoria',
      'new_category_title': 'Criar categoria',
      'category_name': 'Nome da categoria',
      'category_name_required': 'Informe o nome da categoria.',
      'friends_owner_suggestions': 'Sugestões dos seus amigos',
      'tab_expansions': 'Expansões',
      'expansions_title': 'Expansões',
      'expansions_subtitle': 'Complementos e expansões deste jogo.',
      'expansions_empty': 'Nenhuma expansão ainda.',
      'expansion_name': 'Nome da expansão',
      'expansion_notes': 'Observações (opcional)',
      'add_expansion': 'Adicionar expansão',
      'expansion_name_required': 'Informe o nome da expansão.',
      'delete_expansion_title': 'Excluir expansão?',
      'delete_expansion_confirm': 'Remover "{name}" deste jogo?',
      'expansion_added': 'Expansão adicionada.',
      'expansion_removed': 'Expansão removida.',
      'score_custom_step_title': 'Personalizado',
      'score_custom_step_subtitle':
          'Carregue um preset de jogo ou monte sua própria lista de pontuação.',
      'score_presets_title': 'Presets de jogos',
      'score_customize_preset': 'Personalizar itens',
      'score_save_preset': 'Salvar este preset para jogos futuros',
      'score_preset_name': 'Nome do preset',
      'score_preset_name_required': 'Informe um nome para o preset.',
      'score_preset_saved': 'Preset salvo: {name}',
      'score_base_scoring_title': 'Pontuação base',
      'score_end_match_title': 'Encerrar partida?',
      'score_end_match_body':
          'Restou apenas {name} na mesa. Registre a partida ou remova-a.',
      'score_end_match_body_none': 'Não restou nenhum jogador ativo na mesa. Registre a partida ou remova-a.',
      'score_end_match_register': 'Registrar partida',
      'score_end_match_remove': 'Remover partida',
      'expansion_owned': 'Tenho esta expansão',
      'expansion_add_to_wishlist': 'Adicionar à wishlist',
      'expansion_on_wishlist': 'Na wishlist',
      'expansion_added_to_wishlist': 'Expansão adicionada à wishlist.',
      'score_max_points': 'Pontuação máxima',
      'score_card_entry_mode_title': 'Entrada de cartas',
      'score_card_entry_cards_only': 'Apenas as cartas',
      'score_card_entry_cards_input': 'Cartas + digitação',
      'score_card_entry_input_only': 'Apenas digitação',
      'score_cards_tokens_title': 'Toque para adicionar cartas',
      'score_cards_clear': 'Limpar',
      'score_cards_remove_last': 'Remover última',
      'score_select_items_hint': 'Toque em um item para adicionar.',
      'score_item_increment': 'Adicionar um',
      'score_item_decrement': 'Remover um',
      'score_share_result': 'Compartilhar resultado',
      'score_share_result_title': 'Compartilhar partida',
      'score_share_tab_photo': 'Foto',
      'score_share_tab_video': 'Vídeo',
      'score_share_share_photo': 'Compartilhar foto',
      'score_share_share_video': 'Compartilhar vídeo',
      'score_share_generating_video': 'Gerando vídeo {percent}%',
      'score_share_finalizing_video': 'Finalizando vídeo...',
      'score_share_champion': 'Campeão',
      'score_share_champions': 'Campeões',
      'score_share_random_winner': 'Vencedor sorteado',
      'score_share_final_standings': 'Placar final',
      'score_share_points_label': 'pts',
      'score_share_rounds_one': '{count} rodada',
      'score_share_rounds_many': '{count} rodadas',
      'score_share_margin': 'venceu por {margin} pontos',
      'score_share_more_players': '+{count} jogadores',
      'score_share_footer': 'Anotado no BoardPocket',
      'score_share_kicker': 'Fim de partida',
      'score_share_video_cta': 'Anote sua noite de jogos no BoardPocket',
      'score_share_caption': '\u{1F3C6} {winner} venceu {game} com {score} pontos! #BoardPocket \u{1F3B2}',
      'score_share_caption_tie': '\u{1F3C6} Empate no topo: {winners} com {score} pontos em {game}! #BoardPocket \u{1F3B2}',
      'score_share_caption_random': '\u{1F3B2} {winner} venceu {game} com {score} pontos após sorteio! #BoardPocket',
      'scan_barcode': 'Escanear código de barras',
      'barcode_title': 'Escaneie o código da caixa',
      'barcode_hint':
          'Aponte a câmera para o código de barras da caixa do jogo.',
      'barcode_manual_label': 'Ou digite o código',
      'barcode_manual_hint': 'Código EAN-13 ou UPC-A',
      'barcode_manual_button': 'Buscar código',
      'barcode_invalid':
          'Esse código não parece válido. Confira os dígitos e tente de novo.',
      'barcode_permission_denied':
          'Permissão da câmera negada. Você pode digitar o código abaixo.',
      'barcode_camera_unavailable': 'A câmera não está disponível aqui. Você pode digitar o código abaixo.',
      'barcode_searching': 'Consultando o código...',
      'barcode_found': 'Encontrado: {name}',
      'barcode_not_found': 'Não conseguimos identificar esse código ({code}). Busque no catálogo ou cadastre manualmente.',
      'schedule_title': 'Agendar partida',
      'schedule_new': 'Agendar partida',
      'schedule_upcoming': 'Próximas partidas',
      'schedule_empty':
          'Nenhuma partida agendada. Planeje a próxima noite de jogo!',
      'schedule_game_optional': 'Jogo (opcional)',
      'schedule_date': 'Data',
      'schedule_time': 'Hora',
      'schedule_duration': 'Duração',
      'schedule_duration_min': '{min} min',
      'schedule_location': 'Local',
      'schedule_location_hint': 'ex.: Minha casa',
      'schedule_notes': 'Observações',
      'schedule_guests': 'Convidados',
      'schedule_save': 'Salvar agendamento',
      'schedule_share_calendar': 'Adicionar ao calendário (.ics)',
      'schedule_share_text': 'Compartilhar convite',
      'schedule_start_now': 'Começar partida',
      'schedule_delete': 'Excluir agendamento',
      'schedule_when': 'Quando',
      'schedule_where': 'Onde',
      'schedule_who': 'Quem',
      'schedule_invite_title': 'Noite de jogo: {game}',
      'schedule_no_game': 'Noite de jogo',
      'schedule_converted': 'Partida iniciada',
      'schedule_duration_free': 'Livre',
      'schedule_duration_field_hint':
          'Sugerido {min} min — deixe vazio para tempo livre',
      'schedule_share_whatsapp': 'WhatsApp',
      'schedule_share_telegram': 'Telegram',
      'schedule_share_more': 'Mais apps',
      'schedule_options_hint': 'Toque para ver as opções',
      'person_pick_hint': 'Selecione ou pesquise uma pessoa',
      'person_use_name': 'Usar "{name}"',
      'person_no_players':
          'Nenhuma pessoa cadastrada ainda. Digite um nome para continuar.',
      'loan_days_one': '{days} dia',
      'loan_days_many': '{days} dias',
      'loan_category': 'Emprestado',
      'loan_ribbon': 'EMPRESTADO',
      'loan_lend': 'Emprestar jogo',
      'loan_return': 'Marcar devolução',
      'loan_to': 'Emprestado para',
      'loan_borrower': 'Para quem foi emprestado?',
      'loan_borrower_hint': 'Nome',
      'loan_borrower_search_hint': 'Buscar pessoa ou digitar um nome',
      'loan_borrower_free_name':
          'Sem resultado — o nome digitado é usado assim mesmo.',
      'detail_actions': 'Opções do jogo',
      'loan_date': 'Data do empréstimo',
      'loan_description': 'Descrição (opcional)',
      'loan_description_hint': 'ex.: Com expansão, sem sleeves',
      'loan_save': 'Salvar empréstimo',
      'loan_active_since': 'Com {name} desde {date}',
      'loan_history': 'Histórico de empréstimos',
      'loan_returned_on': 'Devolvido em {date}',
      'loan_empty_category': 'Nenhum jogo emprestado no momento.',
      'former_category': 'Já tive',
      'former_register_exit': 'Registrar saída (vendi/doei)',
      'former_kind': 'O que aconteceu?',
      'former_kind_sold': 'Vendido',
      'former_kind_donated': 'Doado',
      'former_kind_other': 'Outro',
      'former_date': 'Data da saída',
      'former_amount': 'Valor (opcional)',
      'former_save': 'Salvar saída',
      'former_back': 'Voltou para a coleção',
      'former_since': '{kind} em {date}',
      'former_history': 'Histórico de saídas',
      'former_empty_category': 'Nenhum jogo que você já teve ainda.',
      'former_note': 'Continua no seu histórico, fora da contagem da estante.',
      'timer_mode_title': 'Cronômetro da partida',
      'timer_mode_none': 'Sem cronômetro',
      'timer_mode_total': 'Tempo total',
      'timer_mode_turn': 'Por turno',
      'timer_turn_budget': 'Tempo por turno',
      'timer_custom_seconds': 'Personalizado (segundos)',
      'timer_turn_of': 'Vez de {name}',
      'timer_pass_turn': 'Passar turno',
      'timer_pause': 'Pausar',
      'timer_resume': 'Retomar',
      'timer_overtime': 'Tempo esgotado!',
      'timer_avg_turn': 'Turno médio {time}',
      'timer_seconds_short': '{s}s',
      'photos_title': 'Fotos da mesa',
      'photos_add': 'Adicionar foto',
      'photos_gallery': 'Galeria',
      'photos_camera': 'Câmera',
      'photos_local_note': 'As fotos ficam só neste aparelho.',
      'photos_delete': 'Excluir foto',
      'photos_empty': 'Nenhuma foto desta partida ainda.',
      'barcode_register_manually': 'Cadastrar manualmente',
      'loan_edit': 'Editar empréstimo',
      'loan_delete': 'Remover empréstimo',
      'loan_delete_title': 'Remover este registro de empréstimo?',
      'loan_delete_body':
          'O registro sai do histórico de empréstimos. Não dá para desfazer.',
      'loan_returned_toggle': 'Já devolvido',
      'loan_return_date': 'Data da devolução',
      'former_edit': 'Editar saída',
      'former_delete': 'Remover saída',
      'former_delete_title': 'Remover este registro de saída?',
      'former_delete_body':
          'O registro sai do histórico de saídas. O jogo fica como está.',
      'category_search_hint': 'Buscar categoria',
      'category_pick_title': 'Escolher categoria',
      'complexity_value': '{value} de 5',
      'complexity_hint': 'Arraste a barra: 0 é o mais leve, 5 o mais pesado.',
      'acquired_at': 'Data de aquisição',
      'acquired_at_hint': 'Quando entrou para a estante',
      'acquired_clear': 'Limpar data',
      'purchase_price': 'Preço pago (opcional)',
      'purchase_price_hint': 'ex.: 199,90',
      'ludopedia_sync_game': 'Sincronizar com a Ludopedia',
      'ludopedia_sync_game_hint': 'Atualiza capa, jogadores, tempo, complexidade, categoria e descrição pela Ludopedia.',
      'ludopedia_sync_no_token': 'Cadastre seu token da Ludopedia em Ajustes > Integrações para sincronizar este jogo.',
      'ludopedia_sync_web':
          'A sincronização com a Ludopedia não está disponível na versão web.',
      'ludopedia_sync_game_done':
          'Jogo atualizado pela Ludopedia. Salve para manter.',
      'ludopedia_sync_not_found':
          'Nenhum jogo encontrado na Ludopedia com este título.',
      'ludopedia_sync_error': 'Não deu para sincronizar com a Ludopedia. Confira o token e a conexão.',
      'stats_title': 'Estatísticas',
      'stats_desc': 'H-index, custo por partida, jogos parados e rivalidades',
      'stats_summary': 'Resumo da coleção',
      'stats_shelf_games': 'Jogos na estante',
      'stats_total_plays': 'Partidas registradas',
      'stats_played_games': 'Jogos jogados ao menos uma vez',
      'stats_never_played': 'Nunca jogados',
      'stats_avg_complexity': 'Complexidade média',
      'stats_invested': 'Investido (com preço)',
      'stats_h_index': 'H-index da coleção',
      'stats_h_index_desc': '{n} jogos jogados pelo menos {n} vezes cada um.',
      'stats_h_index_empty': 'Jogue seus jogos para construir o H-index.',
      'stats_cost_per_play': 'Custo por partida',
      'stats_cost_per_play_empty': 'Informe o preço pago ao editar um jogo para ver o custo por partida.',
      'stats_cost_line': '{price} ÷ {plays} partidas',
      'stats_stale': 'Jogos parados',
      'stats_stale_desc': 'Na estante, sem partida há um tempo.',
      'stats_stale_days': '{days} dias sem jogar',
      'stats_stale_never': 'Nunca jogado',
      'stats_stale_empty': 'Nada empoeirado por aqui. Mesa em dia!',
      'stats_rivalries': 'Rivalidades diretas',
      'stats_rivalries_empty':
          'Finalize partidas com as mesmas pessoas para ver as rivalidades.',
      'stats_rivalry_line':
          '{a} {winsA} × {winsB} {b} · {matches} partidas juntos',
      'stats_last_played': 'Última partida em {date}',
      'detail_acquired': 'Na sua coleção desde {date}',
      'detail_cost_per_play': '{price} por partida',
    },
    'es': {
      'app_name': 'BoardPocket',
      'settings': 'Configuración',
      'appearance': 'Apariencia',
      'dark_mode': 'Modo Oscuro',
      'theme': 'Tema',
      'theme_system': 'Sistema',
      'theme_light': 'Claro',
      'theme_dark': 'Oscuro',
      'select_theme': 'Seleccionar tema',
      'language': 'Idioma',
      'english_us': 'Inglés (EE.UU.)',
      'portuguese': 'Portugués',
      'spanish': 'Español',
      'data_backup': 'Datos y Respaldo',
      'catalog': 'Catálogo de Juegos',
      'catalog_desc': 'Versión {version} del catálogo. La actualización es manual: nada se descarga en segundo plano.',
      'catalog_check': 'Buscar actualizaciones',
      'catalog_up_to_date': 'El catálogo ya está actualizado.',
      'catalog_available': 'Versión {version} disponible: +{added} nuevos, {updated} corregidos, {deleted} eliminados ({kb} KB).',
      'catalog_update_now': 'Actualizar ahora',
      'catalog_not_now': 'Ahora no',
      'catalog_updated': 'Catálogo actualizado a la versión {version}.',
      'catalog_update_failed':
          'No se pudo actualizar el catálogo. Nada cambió.',
      'catalog_needs_app':
          'Un catálogo más nuevo requiere una versión más nueva de la app.',
      'onb_title_1': 'Tu colección, tus partidas',
      'onb_body_1': 'Registra tus juegos de mesa, anota cada partida y mira quién va ganando en tu mesa.',
      'onb_title_2': 'Marcador y sorteadores',
      'onb_body_2': 'Marcador ronda a ronda, dados, sorteo de primer jugador y más, listos para la noche de juegos.',
      'onb_title_3': 'Wishlist y rankings',
      'onb_body_3':
          'Guarda los juegos que quieres y clasifica los que ya tienes.',
      'onb_next': 'Siguiente',
      'onb_skip': 'Saltar',
      'onb_enter': 'Entrar',
      'onb_title_4': 'Integración con Ludopedia',
      'onb_body_4': 'Conecta tu access token de Ludopedia en Ajustes para traer portada, jugadores, duración y complejidad a tus juegos.',
      'onb_name_label': 'Tu nombre (opcional)',
      'catalog_base_title': 'Base completa del catálogo',
      'catalog_base_body': 'Descarga la base completa para buscar, ver descripción y reglas de {games} juegos incluso sin internet. {size}, una sola vez. Recomendamos Wi-Fi.',
      'catalog_base_download': 'Descargar ahora',
      'catalog_base_later': 'Después',
      'catalog_base_downloading': 'Descargando la base...',
      'catalog_base_done': 'Base completa descargada. Las reglas ya están disponibles sin conexión.',
      'catalog_base_failed':
          'No se pudo descargar la base. Nada cambió; inténtalo de nuevo.',
      'catalog_base_no_connection':
          'Sin conexión a internet. Revisa tu red e inténtalo de nuevo.',
      'catalog_base_timeout': 'La descarga tardó demasiado. Revisa tu conexión e inténtalo de nuevo.',
      'catalog_base_cancelled': 'Descarga cancelada. Nada cambió.',
      'catalog_base_unavailable': 'La base completa aún no está publicada. La búsqueda y las portadas siguen funcionando; inténtalo más tarde.',
      'catalog_base_migrations_failed': 'Base descargada, pero la actualización del catálogo falló. Intenta actualizar en Configuración.',
      'catalog_state_missing': 'Base completa no descargada. Búsqueda y portadas funcionan sin conexión; descripción y reglas necesitan la descarga.',
      'catalog_state_ready': 'Base completa descargada: versión {version}, {size} en este dispositivo.',
      'catalog_state_outdated': 'Hay un catálogo más nuevo disponible.',
      'catalog_base_delete': 'Borrar base descargada',
      'catalog_base_delete_confirm': '¿Borrar la base descargada? Búsqueda y portadas siguen funcionando; descripción y reglas necesitarán una nueva descarga.',
      'catalog_base_deleted': 'Base descargada borrada.',
      'catalog_invite_body': 'Descarga la base completa para ver descripción y reglas sin conexión.',
      'upgrade_notice_title': 'La base de juegos ahora es una descarga',
      'upgrade_notice_body': 'Para mantener la app ligera y el catálogo siempre actualizado, la base completa ({size}) ahora se descarga por separado, una sola vez. Tu colección está intacta y la búsqueda sigue funcionando mientras tanto.',
      'settings_help': 'Ayuda',
      'settings_help_desc': 'Ver el tutorial de bienvenida de nuevo',
      'export_import_desc':
          'Exporta o importa tu colección completa como archivo JSON.',
      'export_json': 'Exportar JSON',
      'import_json': 'Importar JSON',
      'about': 'Acerca de',
      'version': 'Versión',
      'privacy_policy': 'Política de Privacidad',
      'collection': 'Colección',
      'wishlist': 'Lista de Deseos',
      'randomizer': 'Aleatorio',
      'name_draw': 'Sorteo de Nombres',
      'finger_picker': 'Selector de Dedos',
      'challenge': 'Desafío',
      'add_game': 'Agregar juego',
      'edit_game': 'Editar Juego',
      'title': 'Título',
      'players': 'Jugadores',
      'time': 'Tiempo',
      'category': 'Categoría',
      'complexity': 'Complejidad',
      'description': 'Descripción',
      'save': 'Guardar',
      'cancel': 'Cancelar',
      'delete': 'Eliminar',
      'edit': 'Editar',
      'buy': 'Comprar',
      'confirm_delete': 'Confirmar Eliminación',
      'delete_game_confirm': '¿Estás seguro de que deseas eliminar este juego?',
      'delete_named_confirm': '¿Estás seguro de que deseas eliminar "{name}"?',
      'total_plays': 'Total de Partidas',
      'win_rate': 'Tasa de Victoria',
      'last_played': 'Última Partida',
      'never': 'Nunca',
      'board_games_collector': 'Coleccionista de Juegos',
      'search_games': 'Buscar juegos...',
      'no_games_found': 'No se encontraron juegos',
      'start_collection': 'Comienza tu colección agregando un juego',
      'backup_exported': '¡Respaldo exportado exitosamente!',
      'backup_imported': '¡Respaldo importado exitosamente!',
      'error_exporting': 'Error al exportar respaldo',
      'error_importing': 'Error al importar respaldo',
      'save_error': 'No se pudo guardar. Inténtalo de nuevo.',
      'delete_error': 'No se pudo eliminar. Inténtalo de nuevo.',
      'load_error': 'Algo salió mal al cargar.',
      'game_not_found': 'Juego no encontrado',
      'try_again': 'Intentar de nuevo',
      'go_back': 'Volver',
      'import_cancelled': 'Importación cancelada',
      'import_confirm_title': '¿Reemplazar todos los datos?',
      'import_confirm_body': 'Este respaldo tiene {games} juegos, {plays} partidas, {wishlist} elementos en la lista de deseos y {players} jugadores. Importar reemplaza todo lo que hay hoy en la app.',
      'invalid_backup': 'Ese archivo no es un respaldo válido de BoardPocket.',
      'select_language': 'Seleccionar Idioma',
      'no_games_yet': 'Aún no hay juegos',
      'tap_to_add_first_game': 'Toca + para agregar tu primer juego',
      'your_wishlist_is_empty': 'Tu lista de deseos está vacía',
      'add_games_you_want': 'Agrega juegos que deseas comprar',
      'all': 'Todos',
      'collection_counter': '{games} juegos \u2022 {plays} partidas',
      'recently_played': 'Jugados recientemente',
      'your_games': 'Tus juegos',
      'see_all': 'Ver todo',
      'sort_by': 'Ordenar por',
      'sort_recent': 'Más recientes',
      'sort_name': 'Nombre',
      'sort_most_played': 'Más jugados',
      'sort_complexity': 'Complejidad',
      'add_another_game': 'Agregar otro juego',
      'expand_collection': 'Amplía tu colección',
      'plays_count': '{count} partidas',
      'wins_percent': '{percent}% victorias',
      'win_count_one': '{count} victoria',
      'win_count_many': '{count} victorias',
      'show_more_days': 'Mostrar más días',
      'no_results_title': 'Ningún juego coincide',
      'no_results_subtitle': 'Prueba otra búsqueda o limpia los filtros.',
      'clear_filters': 'Limpiar filtros',
      'game_night': 'Noche de Juegos',
      'choose_your_fate': 'Elige tu destino',
      'who_starts': '¿Quién empieza el juego? Elige un método abajo.',
      'finger_picker_desc': 'Todos pongan un dedo en la pantalla.',
      'name_draw_desc': 'Selecciona aleatoriamente de tus grupos.',
      'challenges_desc': 'Mini-juegos para decidir el ganador.',
      'randomly_select_player': 'Seleccionar jugador aleatoriamente',
      'enter_player_name': 'Ingresa el nombre del jugador...',
      'no_players_yet': 'Aún no hay jugadores',
      'add_players_to_start': 'Agrega jugadores para empezar el sorteo',
      'drawing': 'Sorteando...',
      'draw_winner': 'SORTEAR GANADOR',
      'the_winner_is': 'EL GANADOR ES',
      'draw_again': 'SORTEAR DE NUEVO',
      'tap_to_close': 'Toca en cualquier lugar para cerrar',
      'add_players': 'Añadir jugadores',
      'session_other_game':
          'Hay una sesión de otro juego en curso. Empezar aquí la descarta.',
      'game_master': 'Maestro del Juego',
      'first_player_decider': 'DECIDIR PRIMER JUGADOR',
      'shuffle_challenge': 'DESAFÍO ALEATORIO',
      'winner_takes_lead': 'El ganador empieza',
      'new_board_game': 'Nuevo Juego de Mesa',
      'upload_cover': 'Subir Portada en Alta Resolución',
      'game_title': 'Título del Juego',
      'enter_game_title': 'Ingresa el título del juego',
      'play_time': 'Tiempo de Juego',
      'add_to_collection': 'Agregar a la Colección',
      'light': 'Ligero',
      'medium': 'Medio',
      'heavy': 'Pesado',
      'expert': 'Experto',
      'never_played': 'Nunca jugado',
      'add_play_session': 'Agregar una sesión de juego',
      'won': 'Ganó',
      'lost': 'Perdió',
      'days_ago': 'días atrás',
      'weeks_ago': 'semanas atrás',
      'months_ago': 'meses atrás',
      'today': 'hoy',
      'yesterday': 'ayer',
      'fingers_count': 'dedos',
      'finger': 'dedo',
      'fingers': 'dedos',
      'tap_to_add_fingers': 'Toca la pantalla para agregar dedos',
      'add_more_fingers_or_start': 'Agrega más dedos o inicia',
      'start_selection': 'INICIAR SELECCIÓN',
      'selecting': 'Seleccionando...',
      'clear_all': 'Limpiar todo',
      'keep_fingers_pressed': '¡Mantén los dedos presionados!',
      'finger_number_won': '¡Dedo # ganó!',
      'play_again': 'JUGAR DE NUEVO',
      'add_at_least_two_fingers': '¡Agrega al menos 2 dedos!',
      'seconds': 'SEGUNDOS',
      'winner_selected': '¡Ganador Seleccionado!',
      'random_game_picker': 'Juego Aleatorio',
      'pick_random_game': 'ELEGIR JUEGO',
      'pick_again': 'ELEGIR OTRO',
      'no_games_to_pick': 'No hay juegos para elegir',
      'add_games_to_use_picker':
          'Agrega juegos a tu colección para usar el selector',
      'tap_to_pick_game': 'Toca el botón para elegir un juego aleatorio',
      'game_available': 'juego disponible',
      'games_available': 'juegos disponibles',
      'tap_card_to_view_details': 'Toca la tarjeta para ver detalles del juego',
      'random_game_picker_desc': 'Deja que el destino elija tu próximo juego.',
      'ranking': 'Ranking',
      'statistics': 'Estadísticas',
      'games_ranking': 'Ranking de Juegos',
      'add_games_to_see_ranking': 'Agrega juegos para ver el ranking',
      'no_games_played_yet': 'Aún no hay juegos jugados',
      'wins_vs_losses': 'Victorias vs Derrotas',
      'wins': 'Victorias',
      'losses': 'Derrotas',
      'no_plays_recorded': 'No hay partidas registradas',
      'most_played_games': 'Juegos Más Jugados',
      'game': 'Juego',
      'plays': 'Partidas',
      'win_rate_short': 'Victoria %',
      'performance_overview': 'Rendimiento',
      'highlights': 'Destacados',
      'games_played': 'Juegos jugados',
      'average_plays_per_game': 'Media de partidas por juego',
      'neutral_plays': 'Partidas neutrales',
      'best_win_streak': 'Mejor racha de victorias',
      'current_streak': 'Racha actual',
      'play_time_total': 'Tiempo jugado',
      'average_session_time': 'Sesión media',
      'most_played_game': 'Juego más jugado',
      'best_win_rate_game': 'Mejor tasa de victorias (3+ partidas)',
      'top_category': 'Categoría más jugada',
      'category_breakdown': 'Por categoría',
      'activity': 'Actividad',
      'activity_last_days': 'Últimos {days} días',
      'activity_summary': '{plays} en los últimos {days} días',
      'loss_count_one': '{count} derrota',
      'loss_count_many': '{count} derrotas',
      'last_played_on': 'Última partida el {date}',

      // Dice Roller Screen
      'dice_roller': 'Lanzador de Dados',
      'dice_roller_desc': 'Elige tus dados y lánzalos.',
      'score_keeper': 'Marcador',
      'score_keeper_desc': 'Suma puntos ronda a ronda.',
      'score_new': 'Nueva partida con marcador',
      'start_match': 'Iniciar partida',
      'score_game_title': 'Título del juego',
      'score_default_game_title': 'Juego de mesa',
      'score_players': 'Jugadores',
      'score_add_player': 'Añadir jugador',
      'score_target': 'Objetivo',
      'score_free': 'Libre',
      'score_start': 'Empezar',
      'score_round': 'Ronda {round}',
      'score_add_round': 'Registrar ronda',
      'score_points': 'Puntos',
      'score_remaining': 'faltan {points}',
      'score_undo': 'Deshacer ronda',
      'score_finish': 'Terminar partida',
      'score_abandon': 'Abandonar partida',
      'score_winner': 'Ganador',
      'score_rematch': 'Revancha',
      'score_resume': 'Partida en curso',
      'active_filters': 'Filtros activos',
      'back_to_score_home': 'Volver al marcador',
      'score_resume_action': 'Retomar partida',
      'score_table_summary': 'Resumen de la mesa',
      'score_matches_count': '{n} partidas jugadas',
      'score_most_wins': 'Más victorias: {name} ({n})',
      'score_min_players': 'Elige al menos 2 jugadores',
      'score_game_search':
          'Busca en tu colección o escribe el nombre del juego',
      'score_suggest_game': 'Sugerir juego',
      'score_suggestions': 'Sugerencias',
      'score_no_collection_games': 'Aún no hay juegos guardados. Escribe un nombre o añade juegos a tu colección para ver sugerencias.',
      'score_invalid_target': 'Introduce un objetivo mayor que 0',
      'score_invalid_points': 'Introduce un número válido para cada jugador',
      'score_current_total': 'Actual: {points}',
      'score_total_after': 'Total: {total}',
      'score_target_reached_title': '¡{players} alcanzó la mayor puntuación!',
      'score_target_reached_body': '{players} llegó a {score} puntos. Termina el juego o continúa para definir las demás posiciones.',
      'score_end_game': 'Terminar juego',
      'score_continue_for_second': 'Continuar para definir el 2º puesto',
      'score_tie_title': '¡Empate en el objetivo!',
      'score_tie_body': '{players} empataron con {score} puntos. Elige cómo decidir la partida.',
      'score_tie_random_winner': 'Sortear un ganador',
      'score_tie_continue_leaders': 'Continuar solo con los empatados',
      'score_tie_end_tied': 'Terminar empatados',
      'score_tie_random_chosen': '¡{name} fue sorteado ganador!',
      'score_tie_continued': 'El desafío continúa entre {players}.',
      'score_target_reached_banner': 'Objetivo alcanzado. Termina el juego o continúa para definir las demás posiciones.',
      'score_board_tab': 'Marcador',
      'score_analysis_tab': 'Análisis por ronda',
      'score_analysis_title': 'Análisis ronda a ronda',
      'score_analysis_subtitle': 'Curva de puntuación acumulada por jugador',
      'score_replay_title': 'Repetición de la partida',
      'score_replay_round': 'Ronda {round} de {total}',
      'score_replay_start': 'Inicio',
      'score_replay_final': 'Final',
      'score_replay_restart': 'Ver de nuevo',
      'score_replay_play': 'Reproducir',
      'score_replay_pause': 'Pausar',
      'score_analysis_empty':
          'Registra una ronda para ver las curvas de puntuación.',
      'score_analysis_section_evolution': 'Evolución',
      'score_analysis_section_stats': 'Estadísticas',
      'score_analysis_stats_overview': 'Resumen de la partida',
      'score_analysis_stats_players': 'Rendimiento por jugador',
      'score_analysis_rounds': 'Rondas',
      'score_analysis_final_margin': 'Margen final',
      'score_analysis_best_round': 'Mejor ronda',
      'score_analysis_most_led': 'Más tiempo liderando',
      'score_analysis_longest_streak': 'Mejor racha',
      'score_analysis_avg_table': 'Promedio por jugador/ronda',
      'score_analysis_rounds_led': '{count} de {total} rondas',
      'score_analysis_streak': '{count} seguidas',
      'score_analysis_avg_round': 'Promedio por ronda',
      'score_analysis_round_wins': 'Rondas ganadas',
      'score_analysis_std_dev': 'Desviación estándar',
      'score_analysis_player_rounds_led': 'Rondas liderando',
      'score_analysis_best_streak': 'Mejor racha',
      'score_analysis_win_rate': '{percent}% de las rondas',
      'score_analysis_insights': 'Lectura de la partida',
      'score_analysis_leader_gap': '{name} lidera por {gap}',
      'score_analysis_tied_lead': 'Empate en la cima',
      'score_analysis_lead_changes': 'Cambios de líder',
      'score_analysis_comeback': '{name} remontó {gap} puntos',
      'score_analysis_hottest':
          '{name} se calentó ({avg}/ronda en las últimas)',
      'score_analysis_projection':
          '{name} llega al objetivo en ~{rounds} rondas a este ritmo',
      'score_analysis_gap_leader': '-{gap} del líder',
      'score_analysis_leading': 'Liderando',
      'score_analysis_recent': 'Últimas 3 rondas',
      'score_analysis_trend': 'Tendencia',
      'score_analysis_consistency': 'Consistencia',
      'score_analysis_zero_rounds': 'Rondas en cero',
      'score_analysis_worst_round': 'Peor ronda',
      'score_analysis_share': 'Parte de los puntos',
      'score_analysis_to_target': 'Para el objetivo',
      'score_analysis_projected': '~{rounds} rondas a este ritmo',
      'score_analysis_zero_players': 'En cero: {names}',
      'score_analysis_rounds_left': 'Quedan {count} rondas',
      'score_analysis_stats_general': 'General',
      'score_analysis_stats_by_player': 'Por jugador',
      'score_analysis_points_share': 'Reparto de puntos',
      'score_analysis_round_summary': 'Ronda a ronda',
      'score_analysis_round_leader': 'Líder: {names} ({total})',
      'score_analysis_round_blank': 'Sin puntos',
      'score_analysis_player_history': 'Historial por ronda',
      'score_analysis_round_chip':
          'R{round}: {points} · {total} pts · #{position}',
      'score_round_best': 'Mejor: {players}',
      'score_final_standings': 'Clasificación final',
      'score_rule': 'Puntuación',
      'score_rule_standard': 'Gana la puntuación más alta',
      'score_rule_standard_desc':
          'Suma puntos en cada ronda; gana el total más alto.',
      'score_rule_lowest': 'Gana la puntuación más baja',
      'score_rule_lowest_desc':
          'Suma puntos en cada ronda; gana el total más bajo.',
      'score_rule_catan': 'Catan',
      'score_rule_catan_desc': 'Cuenta pueblos, ciudades, cartas de PV y los bonus de carretera más larga y ejército más grande.',
      'score_rule_cards': 'Flip 7',
      'score_rule_cards_desc': 'Declara las cartas de la ronda (ej.: 3, 5, 12, +4, x2). La puntuación se suma automáticamente: ×N multiplica y ÷N divide las cartas de número, +N/-N se aplican después y siete números únicos añaden 15. También puedes escribir una fórmula personalizada. El Trece de la Suerte se declara 13! y puede estar junto a un 13 común.',
      'score_rule_custom': 'Personalizado',
      'score_rule_custom_desc': 'Define tus propios elementos de puntuación con cuántos puntos vale cada unidad y anota las cantidades en cada ronda. Sirve para Ticket to Ride, Carcassonne y muchos otros juegos.',
      'score_track_time_title': 'Contar tiempo de la partida',
      'score_track_time_desc': 'Cuenta de principio a fin. Desactívalo para ocultar el cronómetro y no registrar la duración.',
      'score_judge_title': 'Juez de mesa',
      'score_judge_desc':
          'Opcional. El juez no juega ni puntúa; solo se guarda el nombre.',
      'score_judge_field': 'Nombre del juez (opcional)',
      'score_judge_hint': '¿Quién está cuidando la mesa?',
      'score_judge_label': 'Juez: {name}',
      'score_duration': 'Duración',
      'score_withdraw': 'Desistir',
      'score_withdraw_title': '¿Marcar deserción?',
      'score_withdraw_body': '¿{name} dejó la partida? Los puntos ya registrados se conservan y no entrará en las próximas rondas.',
      'score_withdrew': 'Abandonó',
      'score_withdraw_done': '{name} abandonó la partida',
      'score_groups_title': 'Equipos / grupos',
      'score_groups_desc': 'Divide a los jugadores en grupos. El total del grupo es la suma de sus miembros.',
      'score_groups_count': 'Grupos: {count}',
      'score_groups_add': 'Agregar grupo',
      'score_groups_remove': 'Quitar grupo',
      'score_groups_need_two':
          'Asigna jugadores a al menos dos grupos para empezar.',
      'score_group_label': 'Grupo {index}',
      'score_group_round_preview': 'Grupo en esta ronda: {points}',
      'score_custom_categories': 'Elementos de puntuación',
      'score_custom_add': 'Agregar elemento',
      'score_custom_edit': 'Editar elemento',
      'score_custom_name': 'Nombre',
      'score_custom_points_per_unit': 'Puntos por unidad',
      'score_custom_points_hint': 'ej.: 2, o -1 para penalización',
      'score_custom_required': 'Agrega al menos un elemento de puntuación para la regla personalizada.',
      'score_custom_empty':
          'Aún no hay elementos. Agrega los tuyos o carga una plantilla lista.',
      'score_custom_name_required':
          'Ingresa un nombre para el elemento de puntuación.',
      'score_custom_points_invalid':
          'Ingresa una cantidad de puntos válida (entero distinto de cero).',
      'score_custom_unit_points': '× {points} pts',
      'score_templates_title': 'Plantillas listas',
      'score_template_ticket': 'Ticket to Ride',
      'score_template_carcassonne': 'Carcassonne',
      'score_ttr_route_1': 'Rutas de 1 vagón',
      'score_ttr_route_2': 'Rutas de 2 vagones',
      'score_ttr_route_3': 'Rutas de 3 vagones',
      'score_ttr_route_4': 'Rutas de 4 vagones',
      'score_ttr_route_5': 'Rutas de 5 vagones',
      'score_ttr_route_6': 'Rutas de 6 vagones',
      'score_ttr_destinations':
          'Billetes de destino completados (suma de puntos)',
      'score_ttr_incomplete':
          'Billetes de destino incompletos (suma de puntos)',
      'score_ttr_longest': 'Bonus de ruta más larga',
      'score_carc_city_done': 'Ciudades completadas (losetas + escudos)',
      'score_carc_city_open':
          'Ciudades incompletas al final (losetas + escudos)',
      'score_carc_road': 'Caminos (losetas)',
      'score_carc_monastery_done': 'Monasterios completados',
      'score_carc_monastery_open': 'Monasterios incompletos (1 punto cada)',
      'score_carc_monastery_neighbors':
          'Losetas alrededor de monasterios incompletos',
      'score_carc_fields': 'Campos (ciudades completadas adyacentes)',
      'score_share_page_group': 'Grupo',
      'score_cards_label': 'Cartas',
      'score_cards_hint': '3, 5, 12, +4, x2',
      'score_cards_invalid': 'Usa números de carta y operadores separados por coma o espacio (ej.: 3, 5, 12, +4, x2, ÷3).',
      'score_cards_bust': 'Se pasó',
      'card_scan': 'Reconocer cartas por foto',
      'card_scan_title': 'Cartas reconocidas',
      'card_scan_total': 'Puntos sugeridos: {points}',
      'card_scan_apply': 'Usar sugerencia',
      'card_scan_retry': 'Probar otra foto',
      'card_scan_no_cards': 'No se reconoció ninguna carta numerada. Prueba una foto más nítida y bien iluminada.',
      'card_scan_error': 'No se pudo leer la foto. Inténtalo de nuevo.',
      'card_scan_unavailable':
          'El reconocimiento de cartas está disponible en Android e iOS.',
      'card_scan_card_points': '{card} = {points} pts',
      'card_scan_double': '{card} multiplica las cartas de número',
      'card_scan_flip7_bonus': 'Siete números únicos: +15 de bonus Flip 7',
      'card_scan_remove_card': 'Quitar esta carta',
      'card_scan_divide': '{card} divide las cartas de número',
      'card_scan_formula_title': '¿Cómo debe ser el cálculo?',
      'card_scan_formula_standard': 'Operadores solo en los números',
      'card_scan_formula_modifiers_first': 'Modificadores antes de ×N/÷N',
      'card_scan_formula_everything': 'Todo antes de ×N/÷N',
      'card_scan_round_down': 'redondear hacia abajo',
      'card_scan_round_up': 'redondear hacia arriba',
      'card_scan_custom_formula': 'Fórmula personalizada',
      'card_scan_custom_hint': 'ej.: (3+5) × 2 - 4',
      'card_scan_custom_invalid':
          'Fórmula no válida. Usa números, + - × ÷ y paréntesis.',
      'card_scan_photo': 'Foto',
      'card_scan_cards_title': 'Cartas identificadas',
      'card_scan_manual_hint':
          'Añade o ajusta las cartas y la fórmula de abajo.',
      'card_scan_add_card': 'Agregar carta',
      'card_scan_add': 'Agregar',
      'card_scan_card_value': 'Valor',
      'card_scan_card_type': 'Tipo de carta',
      'card_scan_change_type': 'Cambiar tipo de carta',
      'card_scan_increase_value': 'Aumentar valor',
      'card_scan_decrease_value': 'Disminuir valor',
      'card_scan_kind_number': 'Carta de número',
      'card_scan_kind_positive': 'Modificador positivo (+N)',
      'card_scan_kind_negative': 'Modificador negativo (−N)',
      'card_scan_kind_multiply': 'Multiplicador (×N)',
      'card_scan_kind_divide': 'Divisor (÷N)',
      'card_scan_kind_lucky': 'Trece de la suerte (13!)',
      'card_scan_quick_title': 'Cálculo rápido',
      'card_scan_quick_add': 'Sumar',
      'card_scan_quick_subtract': 'Restar',
      'card_scan_quick_multiply': 'Multiplicar',
      'card_scan_quick_divide': 'Dividir',
      'card_scan_reset_formula': 'Usar fórmula de las cartas',
      'score_calculator': 'Calculadora',
      'score_calculator_title': 'Calculadora rápida',
      'score_calculator_basic': 'Básica',
      'score_calculator_advanced': 'Avanzada',
      'score_calculator_formula': 'Fórmula',
      'score_calculator_hint_basic': 'ej.: 10+5-3',
      'score_calculator_hint_advanced': 'ej.: (10+5)×2-10%',
      'score_calculator_invalid': 'Fórmula no válida',
      'score_calculator_result': '= {value}',
      'score_calculator_apply': 'Aplicar',
      'score_calculator_clear': 'Limpiar',
      'score_calculator_backspace': 'Borrar',
      'score_calculator_close': 'Cerrar calculadora',
      'score_calculator_basic_hint': '1+1=2, luego +1=3 (total en secuencia)',
      'score_calculator_advanced_hint': 'ej.: (10+5)×2−10% o 200×30% = 60',
      'score_calculator_percent_hint': 'Usa un valor base: 100×30% = 30',
      'score_calculator_help': 'Cómo funciona la calculadora',
      'score_calculator_help_title': 'Cómo funciona la calculadora',
      'score_calculator_help_basic_title': 'Modo básico',
      'score_calculator_help_basic': 'Solo + y −. Pulsa = para conservar el resultado y seguir la secuencia: 1+1=2, luego +1=3, +1=4.',
      'score_calculator_help_advanced_title': 'Modo avanzado',
      'score_calculator_help_advanced':
          'Escribe o toca fórmulas con +, −, ×, ÷, paréntesis y %.',
      'score_calculator_help_percent_title': 'Cómo funciona el porcentaje',
      'score_calculator_help_percent_intro': 'El % usa el valor anterior:',
      'score_calculator_help_percent_multiply': '200 × 30% = 60 (30 % de 200)',
      'score_calculator_help_percent_add': '100 + 30% = 130 (suma 30 % de 100)',
      'score_calculator_help_percent_subtract':
          '100 − 30% = 70 (quita 30 % de 100)',
      'score_calculator_help_percent_alone':
          '30 % solo es 0,3 y se redondea a 0 — usa siempre un valor base.',
      'score_calculator_help_close': 'Entendido',
      'score_rule_from_game': 'Regla de puntuación del juego seleccionado.',
      'score_cat_settlement': 'Pueblos',
      'score_cat_city': 'Ciudades',
      'score_cat_vp_card': 'Cartas de PV',
      'score_cat_longest_road': 'Carretera más larga',
      'score_cat_largest_army': 'Ejército más grande',
      'score_round_preview': 'Esta ronda: {points}',
      'score_outside_collection': 'Fuera de la colección',
      'score_outside_hint': '¿No está en tu colección? Se guardará en juegos jugados al terminar la partida.',
      'score_outside_detail': 'Este juego fue registrado por el marcador, pero aún no está en tu colección.',
      'score_played_outside_title': 'Jugados fuera de la colección',
      'score_add_to_collection': 'Añadir a la colección',
      'score_added_to_collection': '{name} añadido a tu colección.',
      'score_match_saved': 'Partida guardada en el historial.',
      'score_share_live': 'Compartir en vivo',
      'score_share_unsupported': 'Compartir en vivo genera un código QR desde este dispositivo, así que funciona en la app Android/iOS/desktop en el mismo Wi-Fi. En el navegador, abre la partida en la app para compartirla con personas con o sin la app.',
      'score_share_title': 'Marcador en vivo',
      'score_share_desc': 'Cualquiera en la misma red Wi-Fi puede escanear el código QR o abrir el enlace en el navegador para seguir el marcador en vivo, ver el gráfico de evolución y sugerir sus propios puntos para que los revises. No hace falta app ni cuenta.',
      'score_share_copy': 'Copiar enlace',
      'score_share_copied': 'Enlace copiado',
      'score_share_copy_failed': 'No se pudo copiar el enlace',
      'score_share_stop': 'Dejar de compartir',
      'score_share_error': 'No se pudo iniciar el compartido en vivo. Comprueba que estás conectado a una red Wi-Fi.',
      'score_share_page_live': 'En vivo',
      'score_share_page_finished': 'Partida terminada',
      'score_share_page_round': 'Ronda {round}',
      'score_share_page_winner': 'Ganador',
      'score_share_page_target_reached': 'Meta alcanzada',
      'score_share_page_last_round': 'Última ronda',
      'score_share_page_history': 'Historial de rondas',
      'score_share_page_waiting': 'Esperando la primera ronda',
      'score_share_page_target': 'Meta: {target}',
      'score_share_page_suggest_title': 'Sugerir mis puntos',
      'score_share_page_suggest_hint': 'Elige quién eres y envía tus puntos de esta ronda. El anfitrión aprueba, edita o rechaza cada sugerencia: nada cuenta hasta entonces.',
      'score_share_page_suggest_who': '¿Quién eres?',
      'score_share_page_suggest_points': 'Puntos en esta ronda',
      'score_share_page_suggest_send': 'Enviar sugerencia',
      'score_share_page_suggest_sent':
          '¡Sugerencia enviada! El anfitrión la revisa antes de que cuente.',
      'score_share_page_suggest_error':
          'No se pudo enviar. Comprueba los puntos e inténtalo de nuevo.',
      'score_suggestions_title': 'Sugerencias recibidas',
      'score_suggestions_hint': 'Las sugerencias aprobadas rellenan el registro de la ronda; aún puedes cambiar todo antes de registrar.',
      'score_suggestion_approve': 'Aprobar',
      'score_suggestion_reject': 'Rechazar',
      'score_suggestion_edit_title': 'Editar sugerencia',
      'score_suggested_points': 'Sugerido: {points}',
      'score_join_title': 'Unirse a una partida compartida',
      'score_join_hint': 'Pega el enlace o escanea el código QR del dispositivo anfitrión. Misma Wi-Fi o hotspot.',
      'score_join_link': 'Enlace compartido',
      'score_join_scan': 'Escanear código QR',
      'score_join_connect': 'Conectar',
      'score_join_who': '¿Quién eres en esta partida?',
      'score_join_enter': 'Entrar a la partida',
      'score_join_error': 'No se pudo conectar. Revisa el enlace y que ambos dispositivos estén en la misma red.',
      'score_guest_role_viewer': 'Espectador',
      'score_guest_role_suggester': 'Puede sugerir',
      'score_guest_role_editor': 'Coeditor',
      'score_guest_you_are': 'Eres {name} · {role}',
      'score_guest_host_decides': 'Solo el anfitrión termina la partida.',
      'score_guest_launch_round': 'Registrar ronda',
      'score_guest_round_launched': '¡Ronda registrada!',
      'score_guest_stale_round':
          'Esa ronda ya fue registrada. El marcador se actualizó.',
      'score_guest_revoked': 'El anfitrión retiró tu acceso a esta partida.',
      'score_guest_leave': 'Salir',
      'score_guest_save_copy': 'Guardar copia en mi historial',
      'score_guest_saved_copy': '¡Copia guardada en tu historial!',
      'score_guest_map_people': 'Relacionar personas en este dispositivo',
      'score_guest_import_new': 'Importar como persona nueva',
      'score_guests_title': 'Invitados con la app',
      'score_guests_empty':
          'Nadie se unió con la app todavía. Solo escanear el mismo código QR.',
      'score_guest_revoke': 'Revocar acceso',
      'score_share_desc_app': 'Los invitados siguen en el navegador o se unen con la app escaneando este código QR. Tú eliges quién sugiere o coedita; solo tú terminas la partida.',
      'people': 'Personas',
      'people_desc': 'Perfiles, victorias e historial del marcador.',
      'wizard_step': 'Paso {step} de {total}',
      'wizard_who_plays': '¿Quién juega?',
      'wizard_game_mode': '¿Qué juego y cómo se gana?',
      'wizard_review': 'Revisar y empezar',
      'wizard_continue': 'Continuar',
      'wizard_back': 'Atrás',
      'selected_count': '{count} seleccionados',
      'add_person': 'Añadir persona',
      'person_name': 'Nombre',
      'person_options': 'Opciones de la persona',
      'manage_people': 'Gestionar personas',
      'person_photo_title': 'Avatar de la persona',
      'avatar_style_person': 'Avatar',
      'avatar_style_person_desc': 'Generado por el nombre, hombre o mujer',
      'avatar_style_anime': 'Avatar de anime',
      'avatar_style_anime_desc': 'Retrato estilo anime generado por el nombre',
      'avatar_style_robohash': 'Robohash',
      'avatar_style_robohash_desc': 'Icono clásico de robot',
      'change_photo': 'Cambiar foto',
      'random_icon': 'Icono aleatorio',
      'choose_from_gallery': 'Elegir de la galería',
      'take_photo': 'Tomar foto',
      'remove_photo': 'Quitar foto',
      'edit_name': 'Editar nombre',
      'remove_person': 'Quitar del registro',
      'view_profile': 'Ver perfil',
      'remove_person_title': '¿Quitar a {name}?',
      'remove_person_body': '{name} saldrá del registro y de las próximas partidas. Las partidas pasadas conservan el nombre y los resultados en el historial.',
      'remove_person_owner_body': '{name} está marcado como tú, así que el registro quedará sin dueño. Las partidas pasadas conservan el nombre y los resultados en el historial.',
      'person_removed': '{name} salió del registro.',
      'you_badge': 'tú',
      'this_is_me': 'Soy yo',
      'this_is_me_desc': 'Solo una persona puede estar marcada como tú.',
      'and_word': 'y',
      'mode_target_card_title': 'Llegar al objetivo',
      'mode_target_card_desc': 'Quien llegue primero a {target} puntos gana.',
      'mode_free_card_title': 'Libre',
      'mode_free_card_desc':
          'Juega las rondas que quieras y termina cuando quieras.',
      'review_summary_target': '{game} · {players} · primero a {target}',
      'review_summary_free': '{game} · {players} · juego libre',
      'seat_order': 'Orden de la mesa',
      'seat_order_hint': 'Arrastra para cambiar el orden de los asientos.',
      'person_matches_wins': '{matches} partidas · {wins} victorias',
      'person_no_matches': 'Aún sin partidas',
      'profile_matches': 'Partidas',
      'profile_win_rate': 'Rendimiento',
      'profile_podiums': 'Podios (top 3)',
      'profile_best_score': 'Mayor puntuación',
      'profile_average': 'Promedio por partida',
      'profile_streak': 'Racha actual de victorias',
      'profile_by_game': 'Por juego',
      'profile_history': 'Historial',
      'profile_empty': 'Aún no jugó ninguna partida con marcador. Termina una partida en el Marcador y los números aparecerán aquí.',
      'profile_game_line':
          '{matches} partidas · {wins} victorias · récord {best}',
      'placement_label': '#{placement}',
      'points_label': '{points} pts',
      'last_config_applied': 'Última configuración de este juego aplicada.',
      'play_recorded': 'Jugado',
      'select_dice': 'Selecciona tus dados',
      'select_dice_desc':
          'Toca para añadir un dado, usa el botón - para quitarlo.',
      'no_dice_selected': 'Aún no hay dados. Elige uno arriba para empezar.',
      'your_pool': 'Tus dados',
      'roll_result': 'Resultado',
      'roll': 'Tirada',
      'roll_dice': 'LANZAR LOS DADOS',
      'rolling': 'Lanzando...',
      'total': 'Total',
      'shake_to_roll': 'Agita el teléfono para lanzar',
      'new_challenge': 'NUEVO RETO',
      'min_players': 'Mín. jugadores',
      'max_players': 'Máx. jugadores',
      'remove_cover': 'Quitar portada',
      'search_where_to_buy': 'Buscar dónde comprar',
      'add_to_wishlist': 'Añadir a la wishlist',
      'already_on_wishlist': 'Ya está en la wishlist',
      'added_to_wishlist': 'añadido a tu wishlist',
      'build_number': 'Compilación',
      'session_timer': 'Cronómetro',
      'session_start': 'Iniciar',
      'session_pause': 'Pausar',
      'session_reset': 'Reiniciar',
      'session_finish': 'Finalizar',
      'session_saved': 'Sesión guardada',
      'last_session': 'Última sesión',

      // Cover Search Screen
      'search_covers': 'Buscar Portadas',
      'search_covers_hint': 'Escribe el nombre del juego...',
      'cover_search_no_results': 'No se encontraron imágenes',
      'cover_search_no_results_desc': 'Estas fuentes gratuitas no tienen foto de este juego. Prueba un nombre más corto o sube tu propia portada.',
      'cover_search_error': 'No se pudo buscar las imágenes',
      'cover_search_error_desc': 'Revisa tu conexión e inténtalo de nuevo.',
      'cover_search_busy': 'Demasiadas búsquedas',
      'cover_search_busy_desc': 'Los servicios de imagen nos pidieron ir más despacio. Espera un momento e inténtalo de nuevo.',
      'cover_search_relaxed': 'Sin coincidencia con el nombre completo. Mostrando resultados para \'{query}\'.',
      'open_source': 'Abrir fuente',
      'not_found_title': 'Página no encontrada',
      'not_found_message': 'Esta página no existe o fue movida.',
      'back_to_collection': 'Volver a la colección',
      'startup_error_title': 'No se pudo iniciar BoardPocket',
      'startup_error_message':
          'Algo falló al preparar tu colección. '
          'Tus datos no fueron modificados. Inténtalo de nuevo.',
      'retry': 'Intentar de nuevo',
      'refresh': 'Actualizar',
      'game_name': 'Nombre del Juego',
      'enter_game_name': 'Ingresa el nombre del juego',
      'image_url': 'URL de la Imagen',
      'purchase_link': 'Enlace de Compra',
      'price': 'Precio',
      'edit_wishlist_item': 'Editar Elemento de la Lista',
      'save_changes': 'Guardar Cambios',
      'created_at': 'Creado el',
      'please_enter_game_name': 'Ingresa el nombre del juego',
      'please_enter_game_title': 'Ingresa el título del juego',
      'invalid_url':
          'Ingresa un enlace válido que empiece con http:// o https://',
      'invalid_price': 'Ingresa un precio válido',
      'search_online': 'Buscar en línea',
      'upload_image': 'Subir Imagen',
      'added_on': 'Añadido el {date}',
      'could_not_open_link': 'No se pudo abrir el enlace',
      'reset': 'Reiniciar',
      'start': 'Iniciar',
      'play_again_label': 'Jugar otra vez',
      'cover_search_idle': 'Busca una portada',
      'cover_search_idle_desc': 'Escribe el nombre del juego arriba y elige una portada de las fuentes gratuitas de imágenes.',
      'ranking_game_subtitle': '{plays} • {percent}% de victorias',
      'rank_first': '1.º',
      'rank_second': '2.º',
      'rank_third': '3.º',
      'category_strategy': 'Estrategia',
      'category_party': 'Fiesta',
      'category_euro': 'Euro',
      'category_solo': 'Solo',
      'category_coop': 'Cooperativo',
      'category_abstract': 'Abstracto',
      'category_family': 'Familia',
      'category_none': 'Sin categoría',
      'catalog_title': 'Añadir del catálogo',
      'catalog_subtitle': 'Busca en el catálogo sin conexión y toca para añadir, ya completado.',
      'catalog_search_hint': 'Buscar en el catálogo...',
      'ludopedia_title': 'Ludopedia',
      'ludopedia_connected':
          'Conectado — la búsqueda también consulta Ludopedia',
      'ludopedia_not_connected':
          'Sin conectar — toca para pegar tu access token',
      'ludopedia_token_hint': 'access_token de tu aplicación en Ludopedia',
      'ludopedia_token_help': 'Registra una aplicación en ludopedia.com.br/aplicativos y pega aquí su access_token. Queda solo en este dispositivo y nunca entra en las copias.',
      'ludopedia_clear_token': 'Quitar token',
      'ludopedia_results': 'En Ludopedia',
      'ludopedia_searching': 'Buscando en Ludopedia...',
      'ludopedia_no_results': 'Nada en Ludopedia para esta búsqueda.',
      'ludopedia_unauthorized':
          'Ludopedia rechazó el token (401). Revísalo en Ajustes.',
      'ludopedia_forbidden':
          'Ludopedia denegó el acceso (403) para este token.',
      'ludopedia_network_error':
          'No se pudo contactar Ludopedia. Revisa la conexión.',
      'ludopedia_bad_response': 'Ludopedia respondió en un formato inesperado.',
      'integrations': 'Integraciones',
      'integration_unavailable_web': 'No disponible en la versión web',
      'ludopedia_sync_title': 'Sincronizar juegos con Ludopedia',
      'ludopedia_sync_desc':
          'Actualiza portada, jugadores, duración y complejidad de tus juegos',
      'ludopedia_sync_needs_token':
          'Conecta Ludopedia para sincronizar tus juegos',
      'ludopedia_syncing': 'Sincronizando con Ludopedia...',
      'ludopedia_sync_progress': '{done}/{total} juegos revisados',
      'ludopedia_sync_done': '{updated} actualizados · {notFound} no encontrados · {failed} fallaron',
      'ludopedia_play_sync_title': 'Compartir partidas con Ludopedia',
      'ludopedia_play_sync_desc':
          'Enviar automáticamente las partidas registradas a Ludopedia',
      'ludopedia_play_sync_needs_token':
          'Conecta Ludopedia para compartir tus partidas',
      'catalog_no_results': 'Ningún juego del catálogo coincide',
      'catalog_no_results_desc': 'Prueba otro nombre o regístralo manualmente.',
      'catalog_manual': '¿No lo encontraste? Regístralo manualmente',
      'catalog_already_added': 'Ya está en la colección',
      'catalog_added': '{name} añadido a tu colección',
      'catalog_load_error': 'No se pudo cargar el catálogo sin conexión.',
      'catalog_browse_hint': 'Sugerencias del catálogo',
      'catalog_select_many': 'Seleccionar varios',
      'catalog_add_selected': 'Añadir {count} juegos',
      'catalog_added_many': '{count} juegos añadidos a tu colección',
      'catalog_confirm_title': '¿Añadir a tu colección?',
      'catalog_confirm_body': '¿Tienes este juego?',
      'catalog_confirm_add': 'Añadir a la colección',
      'play_history': 'Historial de partidas',
      'play_history_empty': 'Aún no hay partidas registradas.',
      'game_analysis_title': 'Análisis general',
      'game_analysis_record': 'Partidas ganadas x perdidas',
      'game_analysis_top_winners': 'Mayores ganadores de la mesa',
      'game_analysis_no_winners':
          'Aún no hay partidas finalizadas con jugadores.',
      'game_analysis_avg_time': 'Tiempo medio jugado',
      'game_analysis_total_time': 'Tiempo total jugado',
      'game_analysis_time_none': '—',
      'play_won': 'Victoria',
      'play_lost': 'Derrota',
      'play_delete_confirm': '¿Eliminar esta partida del historial?',
      'play_removed': 'Partida eliminada',
      'rules': 'Reglas',
      'saving': 'Guardando...',
      'tab_overview': 'General',
      'tab_plays': 'Partidas',
      'tab_tutorial': 'Tutorial',
      'tab_ai': 'IA',
      'game_guide_title': 'Reglas, tutoriales e IA',
      'game_guide_tooltip': 'Reglas, tutoriales e IA',
      'score_preset_search': 'Buscar presets',
      'score_preset_count': '{shown} de {total}',
      'score_preset_none': 'Ningún preset encontrado.',
      'score_preset_icon': 'Icono del preset',
      'score_preset_icon_title': 'Elige un icono',
      'session_result_title': '¿Cómo fue la partida?',
      'session_result_body':
          'Tiempo de la sesión: {time}. ¿Contar esta partida?',
      'dont_count': 'No contar',
      'no_rules': 'Aún no hay reglas guardadas para este juego.',
      'tutorial_title': 'Tutoriales en YouTube',
      'tutorial_desc': 'Mira videos de cómo jugar a {game}. Toca un video para abrirlo en la app de YouTube o en una pestaña del navegador.',
      'tutorial_loading': 'Cargando videos...',
      'tutorial_unavailable': 'No se pudieron cargar los videos ahora. Intenta de nuevo o busca en YouTube.',
      'tutorial_search_youtube': 'Buscar en YouTube',
      'ai_title': 'Aprende con IA',
      'ai_desc': 'Pide a una IA que explique cómo jugar a {game}. El texto se copia y se abre en la app o el sitio elegido.',
      'ai_prompt_label': 'Pregunta sugerida',
      'ai_prompt': 'Quiero aprender a jugar a {game}. ¿Puedes explicarme las reglas, el objetivo, cómo funciona un turno y darme algunos consejos para principiantes? Responde en español.',
      'ai_copy_prompt': 'Copiar texto',
      'ai_installed_apps': 'Apps instaladas',
      'ai_checking_apps': 'Comprobando apps de IA instaladas...',
      'ai_no_apps': 'Ninguna de estas apps de IA está instalada en este dispositivo. Puedes abrir sus sitios:',
      'ai_open_websites': 'Abrir en un sitio',
      'ai_option_prefill': 'Abre con el texto ya escrito',
      'ai_option_copy': 'Abre y copia el texto para pegarlo',
      'ai_prompt_copied': 'Texto copiado',
      'ai_copy_failed': 'No se pudo copiar el texto',
      'ai_prompt_copied_paste': 'Texto copiado: solo pégalo',
      'no_description': 'Aún no hay descripción guardada para este juego.',
      'designer': 'Diseñador',
      'tab_collection': 'Colección',
      'tab_randomizer': 'Sorteo',
      'tab_wishlist': 'Lista de Deseos',
      'tab_tools': 'Herramientas',
      'tab_score': 'Marcador',
      'score_history_title': 'Historial de partidas',
      'score_history_search': 'Buscar partida o juego...',
      'score_history_empty': 'Aún no hay partidas aquí. Termina una partida y aparecerá en esta lista.',
      'score_history_no_results':
          'No se encontró ninguna partida para esta búsqueda.',
      'score_history_all': 'Todas',
      'score_history_finished': 'Finalizadas',
      'score_history_abandoned': 'Abandonadas',
      'score_history_date_filter': 'Mes/año',
      'score_history_game_filter': 'Juego',
      'score_history_date_title': 'Filtrar por mes/año',
      'score_history_game_title': 'Filtrar por juego',
      'score_history_year': 'Año',
      'score_history_month': 'Mes',
      'score_history_date_all': 'Cualquier fecha',
      'score_history_year_all': 'Todos los años',
      'score_history_month_all': 'Todos los meses',
      'score_history_clear_filters': 'Limpiar filtros',
      'score_history_apply': 'Aplicar',
      'score_history_game_all': 'Todos los juegos',
      'score_match_options': 'Opciones de la partida',
      'score_latest_matches': 'Últimas partidas',
      'score_new_match': 'Nueva partida',
      'score_home_subtitle': 'Tus partidas y resultados',
      'score_help_tooltip': 'Cómo funciona el marcador',
      'score_empty_title': 'Tu mesa empieza aquí',
      'score_empty_body': 'Anota los puntos ronda a ronda, comparte el marcador con la mesa y revive cada partida en el historial.',
      'score_how_title': 'Cómo funciona',
      'score_how_1': 'Elige el juego y quién va a jugar',
      'score_how_2': 'Anota los puntos de cada ronda',
      'score_how_3': 'Corona al ganador y guárdalo en el historial',
      'score_history_heading': 'Historial',
      'score_history_subtitle': 'Todas tus partidas',
      'score_see_all_f': 'Ver todas',
      'score_in_progress': 'En curso',
      'score_round_of': 'Ronda {round} de {total}',
      'score_players_count': '{count} jugadores',
      'score_ago_minutes': 'hace {count} min',
      'score_ago_hours': 'hace {count} h',
      'score_ago_days': 'hace {count} d',
      'score_points_short': '{points} pts',
      'score_edit_game': 'Editar juego de la partida',
      'score_edit_game_hint': 'Corrige el juego que representó esta partida. El historial, el ranking y los perfiles se actualizan al momento.',
      'score_edit_game_free': 'Título libre',
      'score_edit_game_collection': 'De la colección',
      'score_edit_game_saved': 'Juego de la partida actualizado',
      'score_edit_match': 'Editar partida',
      'score_delete_match': 'Eliminar partida',
      'score_delete_match_title': '¿Eliminar esta partida?',
      'score_delete_match_body': 'La partida sale del historial, los perfiles y el ranking. No se puede deshacer.',
      'score_delete_match_done': 'Partida eliminada',
      'score_edit_match_saved': 'Partida actualizada',
      'score_match_date': 'Fecha de la partida',
      'score_match_players': 'Jugadores',
      'score_match_add_player': 'Añadir jugador',
      'score_match_round_points': 'Puntos por ronda',
      'score_match_audit': 'Historial de ediciones',
      'score_match_audit_empty':
          'Ninguna corrección registrada en esta partida.',
      'score_match_edited': 'editada',
      'friends_games': 'De amigos',
      'friends_add_game': 'Juego de amigo',
      'friends_owner': '¿De quién es el juego? (opcional)',
      'friends_owner_hint': 'ej.: de Gabriel',
      'friends_owned_by': 'De {name}',
      'friends_empty': 'Aún no hay juegos de amigos. Registra un juego que no es tuyo para jugar en el marcador.',
      'friends_already_played': 'Ya jugué',
      'friends_never_played': 'Nunca jugué',
      'friends_all_owners': 'Todos los dueños',
      'tools': 'Herramientas',
      'tools_subtitle': 'Marcador y lista de deseos, todo en un lugar.',
      'wishlist_desc':
          'Juegos que quieres comprar, con precios y enlaces de tiendas.',
      'tab_settings': 'Ajustes',
      'filters': 'Filtros',
      'what_to_play_now': '¿Qué jugar ahora?',
      'up_to_complexity': 'Hasta {n}',
      'not_played_for': 'Sin jugar hace',
      'months_count': '{n} meses',
      'home_shelf': 'En la mesa hoy',
      'home_hero_title': 'Qué tal una partida de',
      'home_play_now': 'Jugar ahora',
      'home_never_played': '{n} nunca jugados',
      'home_dusty': '{n} con polvo (3+ meses)',
      'greeting_morning': 'Buenos días,',
      'greeting_afternoon': 'Buenas tardes,',
      'greeting_evening': 'Buenas noches,',
      'your_collection': 'Tu colección',
      'games_on_shelf': '{n} juegos en la estantería',
      'games_on_shelf_one': '1 juego en la estantería',
      'never_played_label': 'Nunca jugados',
      'dusty_label': 'Con polvo\n3+ meses',
      'play_now_subtitle': 'Encontremos el juego perfecto para esta mesa.',
      'people_count': '{n} personas',
      'complexity_light': 'Ligero',
      'complexity_moderate': 'Moderado',
      'complexity_challenging': 'Desafiante',
      'level_selected': 'Nivel {n} seleccionado',
      'not_played_3_months': 'Sin jugar hace 3 meses',
      'not_played_3_months_sub': 'Sacar de la estantería lo olvidado',
      'only_owned': 'Solo juegos que ya tengo',
      'only_owned_sub': 'En mi colección',
      'play_now_tip': 'Consejo: con {players} jugadores y hasta {minutes} min, tenemos {count} sugerencias para ti.',
      'show_games': 'Mostrar juegos',
      'wishlist_saved': '{n} juegos guardados para comprar',
      'wishlist_saved_one': '1 juego guardado para comprar',
      'up_to_price_200': 'Hasta R\$ 200',
      'wishlist_total': 'Total de la lista',
      'wishlist_total_in': 'en {n} juegos',
      'wishlist_total_in_one': 'en 1 juego',
      'grid_view': 'Cuadrícula',
      'list_view': 'Lista',
      'priority': 'Prioridad',
      'priority_high': 'Prioridad alta',
      'priority_normal': 'Prioridad normal',
      'priority_low': 'Prioridad baja',
      'sort_priority': 'Prioridad',
      'players_at_table': 'Jugadores en la mesa',
      'max_duration': 'Tiempo disponible',
      'up_to_minutes': 'Hasta {n} min',
      'shelf_state': 'Estantería',
      'recently_added': 'Añadidos recientemente',
      'games_found': '{n} juegos',
      'ranking_desc': 'Partidas, victorias y tus juegos más jugados',
      'recorded_win': '¡Victoria registrada!',
      'recorded_loss': '¡Derrota registrada!',
      'played_recently': 'Jugó recientemente',
      'played_hour_ago': 'Jugó hace 1 hora',
      'played_hours_ago': 'Jugó hace {count} horas',
      'played_day_ago': 'Jugó hace 1 día',
      'played_days_ago': 'Jugó hace {count} días',
      'played_month_ago': 'Jugó hace 1 mes',
      'played_months_ago': 'Jugó hace {count} meses',
      'game_count_one': '{count} juego',
      'game_count_many': '{count} juegos',
      'play_count_one': '{count} partida',
      'play_count_many': '{count} partidas',
      'player_one': 'jugador',
      'players_many': 'jugadores',
      'players_up_to_one': 'Hasta {count} jugador',
      'players_up_to_many': 'Hasta {count} jugadores',
      'play_time_per_player': '{time} por jugador',
      'play_time_per_session': '{time} por sesión',
      'catalog_add_selected_one': 'Añadir {count} juego',
      'catalog_added_one': '{count} juego añadido a tu colección',
      'designer_traditional': 'Tradicional',
      'finger_winner': '¡Ganador!',
      'remove_die': 'Quitar d{sides}',
      'wishlist_long_press_hint':
          'Mantén presionado un ítem para ver opciones de tiendas',
      'default_user_name': 'Usuario',
      'share_collection': 'Compartir colección',
      'share_card_title': 'Mi colección',
      'share_card_title_of': 'Colección de {name}',
      'current_price': 'Precio actual',
      'target_price': 'Precio objetivo',
      'price_at_target': '¡En el objetivo!',
      'sort_best_deal': 'Mejor descuento',
      'price_history': 'Historial de precios',
      'no_price_history': 'Aún no hay precios registrados.',
      'target_price_value': 'Objetivo: {price}',
      'edit_user_name': 'Editar nombre',
      'user_name': 'Tu nombre',
      'user_name_hint': '¿Cómo te llamamos?',
      'clear': 'Borrar',
      'tap_to_edit_name': 'Toca para editar tu nombre',
      'games_label': 'Juegos',
      'share_button': 'Compartir',
      'share_text':
          'Mi colección en BoardPocket: {games}, {plays} y {wins}! \u{1F3B2}',
      'share_copied_fallback': 'Compartir no está disponible aquí, así que copiamos el texto para ti.',
      'share_empty_title': 'Nada para compartir todavía',
      'share_empty_desc':
          'Añade primero un juego a tu colección y vuelve para compartirla.',
      'add_category': 'Nueva categoría',
      'new_category_title': 'Crear categoría',
      'category_name': 'Nombre de la categoría',
      'category_name_required': 'Escribe el nombre de la categoría.',
      'friends_owner_suggestions': 'Sugerencias de tus amigos',
      'tab_expansions': 'Expansiones',
      'expansions_title': 'Expansiones',
      'expansions_subtitle': 'Complementos y expansiones de este juego.',
      'expansions_empty': 'Aún no hay expansiones.',
      'expansion_name': 'Nombre de la expansión',
      'expansion_notes': 'Notas (opcional)',
      'add_expansion': 'Añadir expansión',
      'expansion_name_required': 'Escribe el nombre de la expansión.',
      'delete_expansion_title': '¿Eliminar expansión?',
      'delete_expansion_confirm': '¿Quitar "{name}" de este juego?',
      'expansion_added': 'Expansión añadida.',
      'expansion_removed': 'Expansión eliminada.',
      'score_custom_step_title': 'Personalizado',
      'score_custom_step_subtitle':
          'Carga un preset de juego o arma tu propia lista de puntuación.',
      'score_presets_title': 'Presets de juegos',
      'score_customize_preset': 'Personalizar elementos',
      'score_save_preset': 'Guardar este preset para juegos futuros',
      'score_preset_name': 'Nombre del preset',
      'score_preset_name_required': 'Escribe un nombre para el preset.',
      'score_preset_saved': 'Preset guardado: {name}',
      'score_base_scoring_title': 'Puntuación base',
      'score_end_match_title': '¿Terminar partida?',
      'score_end_match_body':
          'Quedó solo {name} en la mesa. Registra la partida o elimínala.',
      'score_end_match_body_none': 'No queda ningún jugador activo en la mesa. Registra la partida o elimínala.',
      'score_end_match_register': 'Registrar partida',
      'score_end_match_remove': 'Eliminar partida',
      'expansion_owned': 'Tengo esta expansión',
      'expansion_add_to_wishlist': 'Añadir a la lista de deseos',
      'expansion_on_wishlist': 'En la lista de deseos',
      'expansion_added_to_wishlist': 'Expansión añadida a la lista de deseos.',
      'score_max_points': 'Puntuación máxima',
      'score_card_entry_mode_title': 'Entrada de cartas',
      'score_card_entry_cards_only': 'Solo cartas',
      'score_card_entry_cards_input': 'Cartas + texto',
      'score_card_entry_input_only': 'Solo texto',
      'score_cards_tokens_title': 'Toca para añadir cartas',
      'score_cards_clear': 'Borrar',
      'score_cards_remove_last': 'Quitar última',
      'score_select_items_hint': 'Toca un elemento para añadir.',
      'score_item_increment': 'Añadir uno',
      'score_item_decrement': 'Quitar uno',
      'score_share_result': 'Compartir resultado',
      'score_share_result_title': 'Compartir partida',
      'score_share_tab_photo': 'Foto',
      'score_share_tab_video': 'Vídeo',
      'score_share_share_photo': 'Compartir foto',
      'score_share_share_video': 'Compartir vídeo',
      'score_share_generating_video': 'Generando vídeo {percent}%',
      'score_share_finalizing_video': 'Finalizando video...',
      'score_share_champion': 'Campeón',
      'score_share_champions': 'Campeones',
      'score_share_random_winner': 'Ganador sorteado',
      'score_share_final_standings': 'Marcador final',
      'score_share_points_label': 'pts',
      'score_share_rounds_one': '{count} ronda',
      'score_share_rounds_many': '{count} rondas',
      'score_share_margin': 'ganó por {margin} puntos',
      'score_share_more_players': '+{count} jugadores',
      'score_share_footer': 'Anotado en BoardPocket',
      'score_share_kicker': 'Fin de la partida',
      'score_share_video_cta': 'Anota tu noche de juegos en BoardPocket',
      'score_share_caption': '\u{1F3C6} {winner} ganó {game} con {score} puntos! #BoardPocket \u{1F3B2}',
      'score_share_caption_tie': '\u{1F3C6} Empate en lo alto: {winners} con {score} puntos en {game}! #BoardPocket \u{1F3B2}',
      'score_share_caption_random': '\u{1F3B2} {winner} ganó {game} con {score} puntos tras un sorteo! #BoardPocket',
      'scan_barcode': 'Escanear código de barras',
      'barcode_title': 'Escanea el código de la caja',
      'barcode_hint':
          'Apunta la cámara al código de barras de la caja del juego.',
      'barcode_manual_label': 'O escribe el código',
      'barcode_manual_hint': 'Código EAN-13 o UPC-A',
      'barcode_manual_button': 'Buscar código',
      'barcode_invalid': 'Ese código no parece válido. Revisa los dígitos e inténtalo de nuevo.',
      'barcode_permission_denied':
          'Permiso de cámara denegado. Puedes escribir el código abajo.',
      'barcode_camera_unavailable':
          'La cámara no está disponible aquí. Puedes escribir el código abajo.',
      'barcode_searching': 'Consultando el código...',
      'barcode_found': 'Encontrado: {name}',
      'barcode_not_found': 'No pudimos identificar ese código ({code}). Busca en el catálogo o regístralo manualmente.',
      'schedule_title': 'Programar partida',
      'schedule_new': 'Programar partida',
      'schedule_upcoming': 'Próximas partidas',
      'schedule_empty':
          'Ninguna partida programada. ¡Planea la próxima noche de juego!',
      'schedule_game_optional': 'Juego (opcional)',
      'schedule_date': 'Fecha',
      'schedule_time': 'Hora',
      'schedule_duration': 'Duración',
      'schedule_duration_min': '{min} min',
      'schedule_location': 'Lugar',
      'schedule_location_hint': 'ej.: Mi casa',
      'schedule_notes': 'Notas',
      'schedule_guests': 'Invitados',
      'schedule_save': 'Guardar programación',
      'schedule_share_calendar': 'Añadir al calendario (.ics)',
      'schedule_share_text': 'Compartir invitación',
      'schedule_start_now': 'Empezar partida',
      'schedule_delete': 'Eliminar programación',
      'schedule_when': 'Cuándo',
      'schedule_where': 'Dónde',
      'schedule_who': 'Quién',
      'schedule_invite_title': 'Noche de juego: {game}',
      'schedule_no_game': 'Noche de juego',
      'schedule_converted': 'Partida iniciada',
      'schedule_duration_free': 'Libre',
      'schedule_duration_field_hint':
          'Sugerido {min} min — deja vacío para tiempo libre',
      'schedule_share_whatsapp': 'WhatsApp',
      'schedule_share_telegram': 'Telegram',
      'schedule_share_more': 'Más apps',
      'schedule_options_hint': 'Toca para ver las opciones',
      'person_pick_hint': 'Selecciona o busca una persona',
      'person_use_name': 'Usar "{name}"',
      'person_no_players':
          'Aún no hay personas registradas. Escribe un nombre para continuar.',
      'loan_days_one': '{days} día',
      'loan_days_many': '{days} días',
      'loan_category': 'Prestado',
      'loan_ribbon': 'PRESTADO',
      'loan_lend': 'Prestar juego',
      'loan_return': 'Marcar devolución',
      'loan_to': 'Prestado a',
      'loan_borrower': '¿A quién se lo prestaste?',
      'loan_borrower_hint': 'Nombre',
      'loan_borrower_search_hint': 'Buscar una persona o escribir un nombre',
      'loan_borrower_free_name': 'Sin resultados: se usa el nombre escrito.',
      'detail_actions': 'Opciones del juego',
      'loan_date': 'Fecha del préstamo',
      'loan_description': 'Descripción (opcional)',
      'loan_description_hint': 'ej.: Con expansión, sin fundas',
      'loan_save': 'Guardar préstamo',
      'loan_active_since': 'Con {name} desde {date}',
      'loan_history': 'Historial de préstamos',
      'loan_returned_on': 'Devuelto el {date}',
      'loan_empty_category': 'Ningún juego prestado ahora.',
      'former_category': 'Lo tuve',
      'former_register_exit': 'Registrar salida (vendí/doné)',
      'former_kind': '¿Qué pasó?',
      'former_kind_sold': 'Vendido',
      'former_kind_donated': 'Donado',
      'former_kind_other': 'Otro',
      'former_date': 'Fecha de salida',
      'former_amount': 'Importe (opcional)',
      'former_save': 'Guardar salida',
      'former_back': 'Volvió a la colección',
      'former_since': '{kind} el {date}',
      'former_history': 'Historial de salidas',
      'former_empty_category': 'Ningún juego que hayas tenido aún.',
      'former_note': 'Sigue en tu historial, fuera del conteo del estante.',
      'timer_mode_title': 'Cronómetro de la partida',
      'timer_mode_none': 'Sin cronómetro',
      'timer_mode_total': 'Tiempo total',
      'timer_mode_turn': 'Por turno',
      'timer_turn_budget': 'Tiempo por turno',
      'timer_custom_seconds': 'Personalizado (segundos)',
      'timer_turn_of': 'Turno de {name}',
      'timer_pass_turn': 'Pasar turno',
      'timer_pause': 'Pausar',
      'timer_resume': 'Continuar',
      'timer_overtime': '¡Tiempo agotado!',
      'timer_avg_turn': 'Turno medio {time}',
      'timer_seconds_short': '{s}s',
      'photos_title': 'Fotos de la mesa',
      'photos_add': 'Añadir foto',
      'photos_gallery': 'Galería',
      'photos_camera': 'Cámara',
      'photos_local_note': 'Las fotos quedan solo en este dispositivo.',
      'photos_delete': 'Eliminar foto',
      'photos_empty': 'Ninguna foto de esta partida aún.',
      'barcode_register_manually': 'Registrar manualmente',
      'loan_edit': 'Editar préstamo',
      'loan_delete': 'Eliminar préstamo',
      'loan_delete_title': '¿Eliminar este registro de préstamo?',
      'loan_delete_body':
          'El registro sale del historial de préstamos. No se puede deshacer.',
      'loan_returned_toggle': 'Ya devuelto',
      'loan_return_date': 'Fecha de devolución',
      'former_edit': 'Editar salida',
      'former_delete': 'Eliminar salida',
      'former_delete_title': '¿Eliminar este registro de salida?',
      'former_delete_body': 'El registro sale del historial de salidas. El juego queda como está.',
      'category_search_hint': 'Buscar categoría',
      'category_pick_title': 'Elegir categoría',
      'complexity_value': '{value} de 5',
      'complexity_hint':
          'Arrastra la barra: 0 es el más ligero, 5 el más pesado.',
      'acquired_at': 'Fecha de adquisición',
      'acquired_at_hint': 'Cuándo entró en tu estantería',
      'acquired_clear': 'Borrar fecha',
      'purchase_price': 'Precio pagado (opcional)',
      'purchase_price_hint': 'ej.: 199,90',
      'ludopedia_sync_game': 'Sincronizar con Ludopedia',
      'ludopedia_sync_game_hint': 'Actualiza portada, jugadores, tiempo, complejidad, categoría y descripción desde Ludopedia.',
      'ludopedia_sync_no_token': 'Registra tu token de Ludopedia en Ajustes > Integraciones para sincronizar este juego.',
      'ludopedia_sync_web': 'La sincronización con Ludopedia no está disponible en la versión web.',
      'ludopedia_sync_game_done':
          'Juego actualizado desde Ludopedia. Guarda para mantenerlo.',
      'ludopedia_sync_not_found':
          'Ningún juego encontrado en Ludopedia con este título.',
      'ludopedia_sync_error': 'No se pudo sincronizar con Ludopedia. Revisa el token y la conexión.',
      'stats_title': 'Estadísticas',
      'stats_desc': 'Índice H, costo por partida, juegos parados y rivalidades',
      'stats_summary': 'Resumen de la colección',
      'stats_shelf_games': 'Juegos en la estantería',
      'stats_total_plays': 'Partidas registradas',
      'stats_played_games': 'Juegos jugados al menos una vez',
      'stats_never_played': 'Nunca jugados',
      'stats_avg_complexity': 'Complejidad media',
      'stats_invested': 'Invertido (con precio)',
      'stats_h_index': 'Índice H de la colección',
      'stats_h_index_desc': '{n} juegos jugados al menos {n} veces cada uno.',
      'stats_h_index_empty': 'Juega tus juegos para construir el índice H.',
      'stats_cost_per_play': 'Costo por partida',
      'stats_cost_per_play_empty': 'Indica el precio pagado al editar un juego para ver su costo por partida.',
      'stats_cost_line': '{price} ÷ {plays} partidas',
      'stats_stale': 'Juegos parados',
      'stats_stale_desc': 'En la estantería, sin partida hace un tiempo.',
      'stats_stale_days': '{days} días sin jugar',
      'stats_stale_never': 'Nunca jugado',
      'stats_stale_empty': 'Nada con polvo por aquí. ¡Mesa al día!',
      'stats_rivalries': 'Rivalidades directas',
      'stats_rivalries_empty':
          'Termina partidas con las mismas personas para ver las rivalidades.',
      'stats_rivalry_line':
          '{a} {winsA} × {winsB} {b} · {matches} partidas juntos',
      'stats_last_played': 'Última partida el {date}',
      'detail_acquired': 'En tu colección desde {date}',
      'detail_cost_per_play': '{price} por partida',
    },
  };

  String getString(String key) {
    final langCode = locale.languageCode;
    // Fall back to English for a key a locale has not translated yet
    // instead of leaking "Missing translation: ..." to the UI; the
    // marker stays for keys that exist in no locale (a coding error).
    return _localizedValues[langCode]?[key] ??
        _localizedValues['en']?[key] ??
        'Missing translation: $key';
  }

  /// Looks a key up in the locale, falling back to English and then to the
  /// challenge tables. Used for the data-driven challenge strings.
  String getTranslatedString(String key) {
    final langCode = locale.languageCode;
    final direct = _localizedValues[langCode]?[key];
    if (direct != null) return direct;

    final challenge =
        challengeTranslations[langCode]?[key] ??
        challengeTranslations['en']?[key];
    if (challenge != null) return challenge;

    return getString(key);
  }

  /// Localised title for a challenge.
  String challengeTitle(Challenge challenge) =>
      getTranslatedString(challenge.titleKey);

  /// Localised description for a challenge.
  String challengeDescription(Challenge challenge) =>
      getTranslatedString(challenge.descriptionKey);

  /// Localised category name.
  String challengeCategory(Challenge challenge) =>
      getTranslatedString(challenge.categoryKey);

  /// Localised difficulty name.
  String challengeDifficulty(Challenge challenge) =>
      getTranslatedString(challenge.difficultyKey);

  String get appName => getString('app_name');
  String get settings => getString('settings');
  String get appearance => getString('appearance');
  String get darkMode => getString('dark_mode');
  String get theme => getString('theme');
  String get themeSystem => getString('theme_system');
  String get themeLight => getString('theme_light');
  String get themeDark => getString('theme_dark');
  String get selectTheme => getString('select_theme');
  String get language => getString('language');
  String get englishUs => getString('english_us');
  String get portuguese => getString('portuguese');
  String get spanish => getString('spanish');
  String get dataBackup => getString('data_backup');
  String get catalog => getString('catalog');
  String get catalogDesc => getString('catalog_desc');
  String get catalogCheck => getString('catalog_check');
  String get catalogUpToDate => getString('catalog_up_to_date');
  String get catalogAvailable => getString('catalog_available');
  String get catalogUpdateNow => getString('catalog_update_now');
  String get catalogNotNow => getString('catalog_not_now');
  String get catalogUpdated => getString('catalog_updated');
  String get catalogUpdateFailed => getString('catalog_update_failed');
  String get catalogNeedsApp => getString('catalog_needs_app');
  String get onbTitle1 => getString('onb_title_1');
  String get onbBody1 => getString('onb_body_1');
  String get onbTitle2 => getString('onb_title_2');
  String get onbBody2 => getString('onb_body_2');
  String get onbTitle3 => getString('onb_title_3');
  String get onbBody3 => getString('onb_body_3');
  String get onbTitle4 => getString('onb_title_4');
  String get onbBody4 => getString('onb_body_4');
  String get onbNext => getString('onb_next');
  String get onbSkip => getString('onb_skip');
  String get onbEnter => getString('onb_enter');
  String get onbNameLabel => getString('onb_name_label');
  String get catalogBaseTitle => getString('catalog_base_title');
  String catalogBaseBody({required String size, required String games}) =>
      getString('catalog_base_body')
          .replaceAll('{size}', size)
          .replaceAll('{games}', games);
  String get catalogBaseDownload => getString('catalog_base_download');
  String get catalogBaseLater => getString('catalog_base_later');
  String get catalogBaseDownloading => getString('catalog_base_downloading');
  String get catalogBaseDone => getString('catalog_base_done');
  String get catalogBaseFailed => getString('catalog_base_failed');
  String get catalogBaseNoConnection => getString('catalog_base_no_connection');
  String get catalogBaseTimeout => getString('catalog_base_timeout');
  String get catalogBaseCancelled => getString('catalog_base_cancelled');
  String get catalogBaseUnavailable => getString('catalog_base_unavailable');
  String get catalogBaseMigrationsFailed =>
      getString('catalog_base_migrations_failed');
  String get catalogStateMissing => getString('catalog_state_missing');
  String catalogStateReady({required int version, required String size}) =>
      getString('catalog_state_ready')
          .replaceAll('{version}', '$version')
          .replaceAll('{size}', size);
  String get catalogStateOutdated => getString('catalog_state_outdated');
  String get catalogBaseDelete => getString('catalog_base_delete');
  String get catalogBaseDeleteConfirm =>
      getString('catalog_base_delete_confirm');
  String get catalogBaseDeleted => getString('catalog_base_deleted');
  String get catalogInviteBody => getString('catalog_invite_body');
  String get upgradeNoticeTitle => getString('upgrade_notice_title');
  String upgradeNoticeBody(String size) =>
      getString('upgrade_notice_body').replaceAll('{size}', size);
  String get settingsHelp => getString('settings_help');
  String get settingsHelpDesc => getString('settings_help_desc');
  String get exportImportDesc => getString('export_import_desc');
  String get exportJson => getString('export_json');
  String get importJson => getString('import_json');
  String get about => getString('about');
  String get version => getString('version');
  String get privacyPolicy => getString('privacy_policy');
  String get collection => getString('collection');
  String get wishlist => getString('wishlist');
  String get randomizer => getString('randomizer');
  String get nameDraw => getString('name_draw');
  String get fingerPicker => getString('finger_picker');
  String get challenge => getString('challenge');
  String get addGame => getString('add_game');
  String get editGame => getString('edit_game');
  String get title => getString('title');
  String get players => getString('players');
  String get time => getString('time');
  String get category => getString('category');
  String get complexity => getString('complexity');
  String get description => getString('description');
  String get catalogTitle => getString('catalog_title');
  String get catalogSubtitle => getString('catalog_subtitle');
  String get catalogSearchHint => getString('catalog_search_hint');
  String get ludopediaTitle => getString('ludopedia_title');
  String get ludopediaConnected => getString('ludopedia_connected');
  String get ludopediaNotConnected => getString('ludopedia_not_connected');
  String get ludopediaTokenHint => getString('ludopedia_token_hint');
  String get ludopediaTokenHelp => getString('ludopedia_token_help');
  String get ludopediaClearToken => getString('ludopedia_clear_token');
  String get ludopediaResults => getString('ludopedia_results');
  String get ludopediaSearching => getString('ludopedia_searching');
  String get ludopediaNoResults => getString('ludopedia_no_results');
  String get ludopediaUnauthorized => getString('ludopedia_unauthorized');
  String get ludopediaForbidden => getString('ludopedia_forbidden');
  String get ludopediaNetworkError => getString('ludopedia_network_error');
  String get ludopediaBadResponse => getString('ludopedia_bad_response');
  String get integrations => getString('integrations');
  String get integrationUnavailableWeb =>
      getString('integration_unavailable_web');
  String get ludopediaSyncTitle => getString('ludopedia_sync_title');
  String get ludopediaSyncDesc => getString('ludopedia_sync_desc');
  String get ludopediaSyncNeedsToken => getString('ludopedia_sync_needs_token');
  String get ludopediaSyncing => getString('ludopedia_syncing');
  String ludopediaSyncProgress({required int done, required int total}) =>
      getString('ludopedia_sync_progress')
          .replaceAll('{done}', '$done')
          .replaceAll('{total}', '$total');
  String ludopediaSyncDone({
    required int updated,
    required int notFound,
    required int failed,
  }) =>
      getString('ludopedia_sync_done')
          .replaceAll('{updated}', '$updated')
          .replaceAll('{notFound}', '$notFound')
          .replaceAll('{failed}', '$failed');
  String get ludopediaPlaySyncTitle => getString('ludopedia_play_sync_title');
  String get ludopediaPlaySyncDesc => getString('ludopedia_play_sync_desc');
  String get ludopediaPlaySyncNeedsToken =>
      getString('ludopedia_play_sync_needs_token');
  String get catalogNoResults => getString('catalog_no_results');
  String get catalogNoResultsDesc => getString('catalog_no_results_desc');
  String get catalogManual => getString('catalog_manual');
  String get catalogAlreadyAdded => getString('catalog_already_added');
  String catalogAdded(String name) =>
      getString('catalog_added').replaceAll('{name}', name);
  String get catalogLoadError => getString('catalog_load_error');
  String get catalogBrowseHint => getString('catalog_browse_hint');
  String get catalogSelectMany => getString('catalog_select_many');
  String catalogAddSelected(int count) => getString(
    count == 1 ? 'catalog_add_selected_one' : 'catalog_add_selected',
  ).replaceAll('{count}', '$count');
  String catalogAddedMany(int count) =>
      getString(count == 1 ? 'catalog_added_one' : 'catalog_added_many')
          .replaceAll('{count}', '$count');
  String get catalogConfirmTitle => getString('catalog_confirm_title');
  String get catalogConfirmBody => getString('catalog_confirm_body');
  String get catalogConfirmAdd => getString('catalog_confirm_add');
  String get playHistory => getString('play_history');
  String get playHistoryEmpty => getString('play_history_empty');
  String get gameAnalysisTitle => getString('game_analysis_title');
  String get gameAnalysisRecord => getString('game_analysis_record');
  String get gameAnalysisTopWinners => getString('game_analysis_top_winners');
  String get gameAnalysisNoWinners => getString('game_analysis_no_winners');
  String get gameAnalysisAvgTime => getString('game_analysis_avg_time');
  String get gameAnalysisTotalTime => getString('game_analysis_total_time');
  String get gameAnalysisTimeNone => getString('game_analysis_time_none');
  String get playWon => getString('play_won');
  String get playLost => getString('play_lost');
  String get playDeleteConfirm => getString('play_delete_confirm');
  String get playRemoved => getString('play_removed');
  String get rules => getString('rules');
  String get saving => getString('saving');
  String get tabOverview => getString('tab_overview');
  String get tabPlays => getString('tab_plays');
  String get tabTutorial => getString('tab_tutorial');
  String get tabAi => getString('tab_ai');
  String get gameGuideTitle => getString('game_guide_title');
  String get gameGuideTooltip => getString('game_guide_tooltip');
  String get sessionResultTitle => getString('session_result_title');
  String sessionResultBody(String time) =>
      getString('session_result_body').replaceAll('{time}', time);
  String get dontCount => getString('dont_count');
  String get noRules => getString('no_rules');
  String get tutorialYoutubeTitle => getString('tutorial_title');
  String tutorialDesc(String game) =>
      getString('tutorial_desc').replaceAll('{game}', game);
  String get tutorialLoading => getString('tutorial_loading');
  String get tutorialUnavailable => getString('tutorial_unavailable');
  String get tutorialSearchYoutube => getString('tutorial_search_youtube');
  String get aiTitle => getString('ai_title');
  String aiDesc(String game) => getString('ai_desc').replaceAll('{game}', game);
  String get aiPromptLabel => getString('ai_prompt_label');
  String aiPrompt(String game) =>
      getString('ai_prompt').replaceAll('{game}', game);
  String get aiCopyPrompt => getString('ai_copy_prompt');
  String get aiInstalledApps => getString('ai_installed_apps');
  String get aiCheckingApps => getString('ai_checking_apps');
  String get aiNoApps => getString('ai_no_apps');
  String get aiOpenWebsites => getString('ai_open_websites');
  String get aiOptionPrefill => getString('ai_option_prefill');
  String get aiOptionCopy => getString('ai_option_copy');
  String get aiPromptCopied => getString('ai_prompt_copied');
  String get aiCopyFailed => getString('ai_copy_failed');
  String get aiPromptCopiedPaste => getString('ai_prompt_copied_paste');
  String get noDescription => getString('no_description');
  String get designer => getString('designer');
  String get save => getString('save');
  String get cancel => getString('cancel');
  String get delete => getString('delete');
  String get edit => getString('edit');
  String get buy => getString('buy');
  String get confirmDelete => getString('confirm_delete');
  String get deleteGameConfirm => getString('delete_game_confirm');
  String deleteNamedConfirm(String name) =>
      getString('delete_named_confirm').replaceAll('{name}', name);
  String get totalPlays => getString('total_plays');
  String get winRate => getString('win_rate');
  String get lastPlayed => getString('last_played');
  String get never => getString('never');
  String get boardGamesCollector => getString('board_games_collector');
  String get searchGames => getString('search_games');
  String get noGamesFound => getString('no_games_found');
  String get startCollection => getString('start_collection');
  String get backupExported => getString('backup_exported');
  String get backupImported => getString('backup_imported');
  String get errorExporting => getString('error_exporting');
  String get errorImporting => getString('error_importing');
  String get saveError => getString('save_error');
  String get deleteError => getString('delete_error');
  String get loadError => getString('load_error');
  String get gameNotFound => getString('game_not_found');
  String get tryAgain => getString('try_again');
  String get goBack => getString('go_back');
  String get importCancelled => getString('import_cancelled');
  String get importConfirmTitle => getString('import_confirm_title');
  String get invalidBackup => getString('invalid_backup');
  String importConfirmBody({
    required int games,
    required int plays,
    required int wishlist,
    required int players,
  }) =>
      getString('import_confirm_body')
          .replaceAll('{games}', '$games')
          .replaceAll('{plays}', '$plays')
          .replaceAll('{wishlist}', '$wishlist')
          .replaceAll('{players}', '$players');
  String get selectLanguage => getString('select_language');

  // Collection Screen
  String get noGamesYet => getString('no_games_yet');
  String get tapToAddFirstGame => getString('tap_to_add_first_game');

  // Wishlist Screen
  String get all => getString('all');
  String gamesCount(int count) =>
      getString(count == 1 ? 'game_count_one' : 'game_count_many')
          .replaceAll('{count}', '$count');

  /// Header counter with correct singular/plural in every locale
  /// ("1 jogo • 1 partida", never "1 jogos").
  String collectionCounter(int games, int plays) =>
      '${gamesCount(games)} \u2022 ${playsCount(plays)}';
  String get recentlyPlayed => getString('recently_played');
  String get yourGames => getString('your_games');
  String get seeAll => getString('see_all');
  String get sortBy => getString('sort_by');
  String get sortRecent => getString('sort_recent');
  String get sortName => getString('sort_name');
  String get sortMostPlayed => getString('sort_most_played');
  String get sortComplexity => getString('sort_complexity');
  String get addAnotherGame => getString('add_another_game');
  String get expandCollection => getString('expand_collection');
  String playsCount(int count) =>
      getString(count == 1 ? 'play_count_one' : 'play_count_many')
          .replaceAll('{count}', '$count');
  String winsPercent(int percent) =>
      getString('wins_percent').replaceAll('{percent}', '$percent');
  String winsCount(int count) =>
      getString(count == 1 ? 'win_count_one' : 'win_count_many')
          .replaceAll('{count}', '$count');
  String lossesCount(int count) =>
      getString(count == 1 ? 'loss_count_one' : 'loss_count_many')
          .replaceAll('{count}', '$count');

  /// "1 dedo" / "3 dedos" (P2-14: the finger picker built this
  /// singular/plural inline; counters live here, with the rest).
  String fingerCountLabel(int count) =>
      '$count ${count == 1 ? finger : fingers}';
  String get showMoreDays => getString('show_more_days');

  /// "3 partidas, 2 vitórias" aggregate label for one game on one day.
  String dayPlaysLabel(int plays, int wins) =>
      '${playsCount(plays)}, ${winsCount(wins)}';
  String get noResultsTitle => getString('no_results_title');
  String get noResultsSubtitle => getString('no_results_subtitle');
  String get clearFilters => getString('clear_filters');
  String get yourWishlistIsEmpty => getString('your_wishlist_is_empty');
  String get addGamesYouWant => getString('add_games_you_want');

  // Randomizer Screen
  String get gameNight => getString('game_night');
  String get chooseYourFate => getString('choose_your_fate');
  String get whoStarts => getString('who_starts');
  String get fingerPickerDesc => getString('finger_picker_desc');
  String get nameDrawDesc => getString('name_draw_desc');
  String get challengesDesc => getString('challenges_desc');

  // Name Draw Screen
  String get randomlySelectPlayer => getString('randomly_select_player');
  String get enterPlayerName => getString('enter_player_name');
  String get noPlayersYet => getString('no_players_yet');
  String get addPlayersToStart => getString('add_players_to_start');
  String get drawing => getString('drawing');
  String get drawWinner => getString('draw_winner');
  String get theWinnerIs => getString('the_winner_is');
  String get drawAgain => getString('draw_again');
  String get tapToClose => getString('tap_to_close');
  String get addPlayers => getString('add_players');
  String get sessionOtherGame => getString('session_other_game');

  // Challenge Screen
  String get gameMaster => getString('game_master');
  String get firstPlayerDecider => getString('first_player_decider');
  String get shuffleChallenge => getString('shuffle_challenge');
  String get winnerTakesLead => getString('winner_takes_lead');

  // Add Game Screen
  String get newBoardGame => getString('new_board_game');
  String get uploadCover => getString('upload_cover');
  String get gameTitle => getString('game_title');
  String get enterGameTitle => getString('enter_game_title');
  String get playTime => getString('play_time');
  String get addToCollection => getString('add_to_collection');
  String get light => getString('light');
  String get medium => getString('medium');
  String get heavy => getString('heavy');
  String get expert => getString('expert');

  // Game Detail Screen
  String get neverPlayed => getString('never_played');
  String get addPlaySession => getString('add_play_session');
  String get won => getString('won');
  String get lost => getString('lost');
  String get daysAgo => getString('days_ago');
  String get weeksAgo => getString('weeks_ago');
  String get monthsAgo => getString('months_ago');
  String get today => getString('today');
  String get yesterday => getString('yesterday');

  // Finger Picker Screen
  String get fingersCount => getString('fingers_count');
  String get finger => getString('finger');
  String get fingers => getString('fingers');
  String get tapToAddFingers => getString('tap_to_add_fingers');
  String get addMoreFingersOrStart => getString('add_more_fingers_or_start');
  String get startSelection => getString('start_selection');
  String get clearAll => getString('clear_all');
  String get selecting => getString('selecting');
  String get keepFingersPressed => getString('keep_fingers_pressed');
  String get fingerNumberWon => getString('finger_number_won');
  String get playAgain => getString('play_again');
  String get addAtLeastTwoFingers => getString('add_at_least_two_fingers');
  String get seconds => getString('seconds');
  String get winnerSelected => getString('winner_selected');

  // Random Game Picker Screen
  String get randomGamePicker => getString('random_game_picker');
  String get pickRandomGame => getString('pick_random_game');
  String get pickAgain => getString('pick_again');
  String get noGamesToPick => getString('no_games_to_pick');
  String get addGamesToUsePicker => getString('add_games_to_use_picker');
  String get tapToPickGame => getString('tap_to_pick_game');
  String get gameAvailable => getString('game_available');
  String get gamesAvailable => getString('games_available');
  String get tapCardToViewDetails => getString('tap_card_to_view_details');
  String get randomGamePickerDesc => getString('random_game_picker_desc');

  // Ranking Screen
  String get ranking => getString('ranking');
  String get statistics => getString('statistics');
  String get gamesRanking => getString('games_ranking');
  String get addGamesToSeeRanking => getString('add_games_to_see_ranking');
  String get noGamesPlayedYet => getString('no_games_played_yet');
  String get winsVsLosses => getString('wins_vs_losses');
  String get wins => getString('wins');
  String get losses => getString('losses');
  String get noPlaysRecorded => getString('no_plays_recorded');
  String get mostPlayedGames => getString('most_played_games');
  String get game => getString('game');
  String get plays => getString('plays');
  String get winRateShort => getString('win_rate_short');
  String get performanceOverview => getString('performance_overview');
  String get highlights => getString('highlights');
  String get gamesPlayed => getString('games_played');
  String get averagePlaysPerGame => getString('average_plays_per_game');
  String get neutralPlays => getString('neutral_plays');
  String get bestWinStreak => getString('best_win_streak');
  String get currentStreak => getString('current_streak');
  String get playTimeTotal => getString('play_time_total');
  String get averageSessionTime => getString('average_session_time');
  String get mostPlayedGame => getString('most_played_game');
  String get bestWinRateGame => getString('best_win_rate_game');
  String get topCategory => getString('top_category');
  String get categoryBreakdown => getString('category_breakdown');
  String get activity => getString('activity');

  // Dice Roller Screen
  String get diceRoller => getString('dice_roller');
  String get diceRollerDesc => getString('dice_roller_desc');
  String get scoreKeeper => getString('score_keeper');
  String get scoreKeeperDesc => getString('score_keeper_desc');
  String get scoreNew => getString('score_new');
  String get startMatch => getString('start_match');
  String get scoreGameTitle => getString('score_game_title');
  String get scoreDefaultGameTitle => getString('score_default_game_title');
  String get scorePlayers => getString('score_players');
  String get scoreAddPlayer => getString('score_add_player');
  String get scoreTarget => getString('score_target');
  String get scoreFree => getString('score_free');
  String get scoreStart => getString('score_start');
  String scoreRound(int round) =>
      getString('score_round').replaceAll('{round}', '$round');
  String get scoreAddRound => getString('score_add_round');
  String get scorePoints => getString('score_points');
  String scoreRemaining(int points) =>
      getString('score_remaining').replaceAll('{points}', '$points');
  String get scoreUndo => getString('score_undo');
  String get scoreFinish => getString('score_finish');
  String get scoreAbandon => getString('score_abandon');
  String get scoreWinner => getString('score_winner');
  String get scoreRematch => getString('score_rematch');
  String get scoreResume => getString('score_resume');
  String get activeFilters => getString('active_filters');
  String get backToScoreHome => getString('back_to_score_home');
  String get scoreResumeAction => getString('score_resume_action');
  String get scoreTableSummary => getString('score_table_summary');
  String scoreMatchesCount(int n) =>
      getString('score_matches_count').replaceAll('{n}', '$n');
  String scoreMostWins(String name, int n) =>
      getString('score_most_wins')
          .replaceAll('{name}', name)
          .replaceAll('{n}', '$n');
  String get scoreMinPlayers => getString('score_min_players');
  String get scoreGameSearch => getString('score_game_search');
  String get scoreSuggestGame => getString('score_suggest_game');
  String get scoreSuggestions => getString('score_suggestions');
  String get scoreNoCollectionGames => getString('score_no_collection_games');
  String get scoreInvalidTarget => getString('score_invalid_target');
  String get scoreInvalidPoints => getString('score_invalid_points');
  String scoreCurrentTotal(int points) =>
      getString('score_current_total').replaceAll('{points}', '$points');
  String scoreTotalAfter(int total) =>
      getString('score_total_after').replaceAll('{total}', '$total');
  String scoreTargetReachedTitle(String players) =>
      getString('score_target_reached_title').replaceAll('{players}', players);
  String scoreTargetReachedBody(String players, int score) =>
      getString('score_target_reached_body')
          .replaceAll('{players}', players)
          .replaceAll('{score}', '$score');
  String get scoreEndGame => getString('score_end_game');
  String get scoreContinueForSecond => getString('score_continue_for_second');
  String get scoreTieTitle => getString('score_tie_title');
  String scoreTieBody(String players, int score) =>
      getString('score_tie_body')
          .replaceAll('{players}', players)
          .replaceAll('{score}', '$score');
  String get scoreTieRandomWinner => getString('score_tie_random_winner');
  String get scoreTieContinueLeaders => getString('score_tie_continue_leaders');
  String get scoreTieEndTied => getString('score_tie_end_tied');
  String scoreTieRandomChosen(String name) =>
      getString('score_tie_random_chosen').replaceAll('{name}', name);
  String scoreTieContinued(String players) =>
      getString('score_tie_continued').replaceAll('{players}', players);
  String get scoreTargetReachedBanner =>
      getString('score_target_reached_banner');
  String get scoreBoardTab => getString('score_board_tab');
  String get scoreAnalysisTab => getString('score_analysis_tab');
  String get scoreAnalysisTitle => getString('score_analysis_title');
  String get scoreAnalysisSubtitle => getString('score_analysis_subtitle');
  String get scoreReplayTitle => getString('score_replay_title');
  String get scoreReplayRoundTemplate => getString('score_replay_round');
  String scoreReplayRound(int round, int total) => scoreReplayRoundTemplate
      .replaceAll('{round}', '$round')
      .replaceAll('{total}', '$total');
  String get scoreReplayStart => getString('score_replay_start');
  String get scoreReplayFinal => getString('score_replay_final');
  String get scoreReplayRestart => getString('score_replay_restart');
  String get scoreReplayPlay => getString('score_replay_play');
  String get scoreReplayPause => getString('score_replay_pause');
  String get scoreAnalysisEmpty => getString('score_analysis_empty');
  String get scoreAnalysisSectionEvolution =>
      getString('score_analysis_section_evolution');
  String get scoreAnalysisSectionStats =>
      getString('score_analysis_section_stats');
  String get scoreAnalysisStatsOverview =>
      getString('score_analysis_stats_overview');
  String get scoreAnalysisStatsPlayers =>
      getString('score_analysis_stats_players');
  String get scoreAnalysisRounds => getString('score_analysis_rounds');
  String get scoreAnalysisFinalMargin =>
      getString('score_analysis_final_margin');
  String get scoreAnalysisBestRound => getString('score_analysis_best_round');
  String get scoreAnalysisMostLed => getString('score_analysis_most_led');
  String get scoreAnalysisLongestStreak =>
      getString('score_analysis_longest_streak');
  String get scoreAnalysisAvgTable => getString('score_analysis_avg_table');
  String scoreAnalysisRoundsLed(int count, int total) =>
      getString('score_analysis_rounds_led')
          .replaceAll('{count}', '$count')
          .replaceAll('{total}', '$total');
  String scoreAnalysisStreak(int count) =>
      getString('score_analysis_streak').replaceAll('{count}', '$count');
  String get scoreAnalysisAvgRound => getString('score_analysis_avg_round');
  String get scoreAnalysisRoundWins => getString('score_analysis_round_wins');
  String get scoreAnalysisStdDev => getString('score_analysis_std_dev');
  String get scoreAnalysisPlayerRoundsLed =>
      getString('score_analysis_player_rounds_led');
  String get scoreAnalysisBestStreak => getString('score_analysis_best_streak');
  String scoreAnalysisWinRate(int percent) =>
      getString('score_analysis_win_rate').replaceAll('{percent}', '$percent');
  String get scoreAnalysisInsights => getString('score_analysis_insights');
  String scoreAnalysisLeaderGap(String name, int gap) =>
      getString('score_analysis_leader_gap')
          .replaceAll('{name}', name)
          .replaceAll('{gap}', '$gap');
  String get scoreAnalysisTiedLead => getString('score_analysis_tied_lead');
  String get scoreAnalysisLeadChanges =>
      getString('score_analysis_lead_changes');
  String scoreAnalysisComeback(String name, int gap) =>
      getString('score_analysis_comeback')
          .replaceAll('{name}', name)
          .replaceAll('{gap}', '$gap');
  String scoreAnalysisHottest(String name, String avg) =>
      getString('score_analysis_hottest')
          .replaceAll('{name}', name)
          .replaceAll('{avg}', avg);
  String scoreAnalysisProjection(String name, int rounds) =>
      getString('score_analysis_projection')
          .replaceAll('{name}', name)
          .replaceAll('{rounds}', '$rounds');
  String scoreAnalysisGapLeader(int gap) =>
      getString('score_analysis_gap_leader').replaceAll('{gap}', '$gap');
  String get scoreAnalysisLeading => getString('score_analysis_leading');
  String get scoreAnalysisRecent => getString('score_analysis_recent');
  String get scoreAnalysisTrend => getString('score_analysis_trend');
  String get scoreAnalysisConsistency =>
      getString('score_analysis_consistency');
  String get scoreAnalysisZeroRounds => getString('score_analysis_zero_rounds');
  String get scoreAnalysisWorstRound => getString('score_analysis_worst_round');
  String get scoreAnalysisShare => getString('score_analysis_share');
  String get scoreAnalysisToTarget => getString('score_analysis_to_target');
  String scoreAnalysisProjected(int rounds) =>
      getString('score_analysis_projected').replaceAll('{rounds}', '$rounds');
  String scoreAnalysisZeroPlayers(String names) =>
      getString('score_analysis_zero_players').replaceAll('{names}', names);
  String scoreAnalysisRoundsLeft(int count) =>
      getString('score_analysis_rounds_left').replaceAll('{count}', '$count');
  String get scoreAnalysisStatsGeneral =>
      getString('score_analysis_stats_general');
  String get scoreAnalysisStatsByPlayer =>
      getString('score_analysis_stats_by_player');
  String get scoreAnalysisPointsShare =>
      getString('score_analysis_points_share');
  String get scoreAnalysisRoundSummary =>
      getString('score_analysis_round_summary');
  String scoreAnalysisRoundLeader(String names, int total) =>
      getString('score_analysis_round_leader')
          .replaceAll('{names}', names)
          .replaceAll('{total}', '$total');
  String get scoreAnalysisRoundBlank => getString('score_analysis_round_blank');
  String get scoreAnalysisPlayerHistory =>
      getString('score_analysis_player_history');
  String scoreAnalysisRoundChip(
    int round,
    String points,
    int total,
    int position,
  ) =>
      getString('score_analysis_round_chip')
          .replaceAll('{round}', '$round')
          .replaceAll('{points}', points)
          .replaceAll('{total}', '$total')
          .replaceAll('{position}', '$position');
  String scoreRoundBest(String players) =>
      getString('score_round_best').replaceAll('{players}', players);
  String get scoreFinalStandings => getString('score_final_standings');

  String get scoreRule => getString('score_rule');
  String scoreRuleLabel(String rule) => switch (rule) {
    'lowest' => getString('score_rule_lowest'),
    'catan' => getString('score_rule_catan'),
    'cards' => getString('score_rule_cards'),
    'custom' => getString('score_rule_custom'),
    _ => getString('score_rule_standard'),
  };
  String scoreRuleDesc(String rule) => switch (rule) {
    'lowest' => getString('score_rule_lowest_desc'),
    'catan' => getString('score_rule_catan_desc'),
    'cards' => getString('score_rule_cards_desc'),
    'custom' => getString('score_rule_custom_desc'),
    _ => getString('score_rule_standard_desc'),
  };
  String get scoreTrackTimeTitle => getString('score_track_time_title');
  String get scoreTrackTimeDesc => getString('score_track_time_desc');
  String get scheduleTitle => getString('schedule_title');
  String get scheduleNew => getString('schedule_new');
  String get scheduleUpcoming => getString('schedule_upcoming');
  String get scheduleEmpty => getString('schedule_empty');
  String get scheduleGameOptional => getString('schedule_game_optional');
  String get scheduleDate => getString('schedule_date');
  String get scheduleTime => getString('schedule_time');
  String get scheduleDuration => getString('schedule_duration');
  String scheduleDurationMin(String min) =>
      getString('schedule_duration_min').replaceAll('{min}', min);
  String get scheduleLocation => getString('schedule_location');
  String get scheduleLocationHint => getString('schedule_location_hint');
  String get scheduleNotes => getString('schedule_notes');
  String get scheduleGuests => getString('schedule_guests');
  String get scheduleSave => getString('schedule_save');
  String get scheduleShareCalendar => getString('schedule_share_calendar');
  String get scheduleShareText => getString('schedule_share_text');
  String get scheduleStartNow => getString('schedule_start_now');
  String get scheduleDelete => getString('schedule_delete');
  String get scheduleWhen => getString('schedule_when');
  String get scheduleWhere => getString('schedule_where');
  String get scheduleWho => getString('schedule_who');
  String scheduleInviteTitle(String game) =>
      getString('schedule_invite_title').replaceAll('{game}', game);
  String get scheduleNoGame => getString('schedule_no_game');
  String get scheduleConverted => getString('schedule_converted');
  String get scheduleDurationFree => getString('schedule_duration_free');
  String scheduleDurationFieldHint(String min) =>
      getString('schedule_duration_field_hint').replaceAll('{min}', min);
  String get scheduleShareWhatsapp => getString('schedule_share_whatsapp');
  String get scheduleShareTelegram => getString('schedule_share_telegram');
  String get scheduleShareMore => getString('schedule_share_more');
  String get scheduleOptionsHint => getString('schedule_options_hint');
  String get personPickHint => getString('person_pick_hint');
  String personUseName(String name) =>
      getString('person_use_name').replaceAll('{name}', name);
  String get personNoPlayers => getString('person_no_players');
  String loanDays(int days) =>
      getString(days == 1 ? 'loan_days_one' : 'loan_days_many')
          .replaceAll('{days}', '$days');
  String get loanCategory => getString('loan_category');
  String get loanRibbon => getString('loan_ribbon');

  String get loanEdit => getString('loan_edit');
  String get loanDelete => getString('loan_delete');
  String get loanDeleteTitle => getString('loan_delete_title');
  String get loanDeleteBody => getString('loan_delete_body');
  String get loanReturnedToggle => getString('loan_returned_toggle');
  String get loanReturnDate => getString('loan_return_date');
  String get formerEdit => getString('former_edit');
  String get formerDelete => getString('former_delete');
  String get formerDeleteTitle => getString('former_delete_title');
  String get formerDeleteBody => getString('former_delete_body');
  String get categorySearchHint => getString('category_search_hint');
  String get categoryPickTitle => getString('category_pick_title');
  String complexityValue(String value) =>
      getString('complexity_value').replaceAll('{value}', value);
  String get complexityHint => getString('complexity_hint');
  String get acquiredAt => getString('acquired_at');
  String get acquiredAtHint => getString('acquired_at_hint');
  String get acquiredClear => getString('acquired_clear');
  String get purchasePrice => getString('purchase_price');
  String get purchasePriceHint => getString('purchase_price_hint');
  String get ludopediaSyncGame => getString('ludopedia_sync_game');
  String get ludopediaSyncGameHint => getString('ludopedia_sync_game_hint');
  String get ludopediaSyncNoToken => getString('ludopedia_sync_no_token');
  String get ludopediaSyncWeb => getString('ludopedia_sync_web');
  String get ludopediaSyncGameDone => getString('ludopedia_sync_game_done');
  String get ludopediaSyncNotFound => getString('ludopedia_sync_not_found');
  String get ludopediaSyncError => getString('ludopedia_sync_error');
  String get statsTitle => getString('stats_title');
  String get statsDesc => getString('stats_desc');
  String get statsSummary => getString('stats_summary');
  String get statsShelfGames => getString('stats_shelf_games');
  String get statsTotalPlays => getString('stats_total_plays');
  String get statsPlayedGames => getString('stats_played_games');
  String get statsNeverPlayed => getString('stats_never_played');
  String get statsAvgComplexity => getString('stats_avg_complexity');
  String get statsInvested => getString('stats_invested');
  String get statsHIndex => getString('stats_h_index');
  String statsHIndexDesc(int n) =>
      getString('stats_h_index_desc').replaceAll('{n}', '$n');
  String get statsHIndexEmpty => getString('stats_h_index_empty');
  String get statsCostPerPlay => getString('stats_cost_per_play');
  String get statsCostPerPlayEmpty => getString('stats_cost_per_play_empty');
  String statsCostLine(String price, int plays) =>
      getString('stats_cost_line')
          .replaceAll('{price}', price)
          .replaceAll('{plays}', '$plays');
  String get statsStale => getString('stats_stale');
  String get statsStaleDesc => getString('stats_stale_desc');
  String statsStaleDays(int days) =>
      getString('stats_stale_days').replaceAll('{days}', '$days');
  String get statsStaleNever => getString('stats_stale_never');
  String get statsStaleEmpty => getString('stats_stale_empty');
  String get statsRivalries => getString('stats_rivalries');
  String get statsRivalriesEmpty => getString('stats_rivalries_empty');
  String statsRivalryLine(
    String a,
    int winsA,
    int winsB,
    String b,
    int matches,
  ) =>
      getString('stats_rivalry_line')
          .replaceAll('{a}', a)
          .replaceAll('{winsA}', '$winsA')
          .replaceAll('{winsB}', '$winsB')
          .replaceAll('{b}', b)
          .replaceAll('{matches}', '$matches');
  String statsLastPlayed(String date) =>
      getString('stats_last_played').replaceAll('{date}', date);
  String detailAcquired(String date) =>
      getString('detail_acquired').replaceAll('{date}', date);
  String detailCostPerPlay(String price) =>
      getString('detail_cost_per_play').replaceAll('{price}', price);
  String get loanLend => getString('loan_lend');
  String get loanReturn => getString('loan_return');
  String get loanTo => getString('loan_to');
  String get loanBorrower => getString('loan_borrower');
  String get loanBorrowerHint => getString('loan_borrower_hint');
  String get loanBorrowerSearchHint => getString('loan_borrower_search_hint');
  String get loanBorrowerFreeName => getString('loan_borrower_free_name');
  String get detailActions => getString('detail_actions');
  String get loanDate => getString('loan_date');
  String get loanDescription => getString('loan_description');
  String get loanDescriptionHint => getString('loan_description_hint');
  String get loanSave => getString('loan_save');
  String loanActiveSince(String name, String date) =>
      getString('loan_active_since')
          .replaceAll('{name}', name)
          .replaceAll('{date}', date);
  String get loanHistory => getString('loan_history');
  String loanReturnedOn(String date) =>
      getString('loan_returned_on').replaceAll('{date}', date);
  String get loanEmptyCategory => getString('loan_empty_category');
  String get formerCategory => getString('former_category');
  String get formerRegisterExit => getString('former_register_exit');
  String get formerKind => getString('former_kind');
  String get formerKindSold => getString('former_kind_sold');
  String get formerKindDonated => getString('former_kind_donated');
  String get formerKindOther => getString('former_kind_other');
  String get formerDate => getString('former_date');
  String get formerAmount => getString('former_amount');
  String get formerSave => getString('former_save');
  String get formerBack => getString('former_back');
  String formerSince(String kind, String date) =>
      getString('former_since')
          .replaceAll('{kind}', kind)
          .replaceAll('{date}', date);
  String get formerHistory => getString('former_history');
  String get formerEmptyCategory => getString('former_empty_category');
  String get formerNote => getString('former_note');
  String get timerModeTitle => getString('timer_mode_title');
  String get timerModeNone => getString('timer_mode_none');
  String get timerModeTotal => getString('timer_mode_total');
  String get timerModeTurn => getString('timer_mode_turn');
  String get timerTurnBudget => getString('timer_turn_budget');
  String get timerCustomSeconds => getString('timer_custom_seconds');
  String timerTurnOf(String name) =>
      getString('timer_turn_of').replaceAll('{name}', name);
  String get timerPassTurn => getString('timer_pass_turn');
  String get timerPause => getString('timer_pause');
  String get timerResume => getString('timer_resume');
  String get timerOvertime => getString('timer_overtime');
  String timerAvgTurn(String time) =>
      getString('timer_avg_turn').replaceAll('{time}', time);
  String timerSecondsShort(String s) =>
      getString('timer_seconds_short').replaceAll('{s}', s);
  String get photosTitle => getString('photos_title');
  String get photosAdd => getString('photos_add');
  String get photosGallery => getString('photos_gallery');
  String get photosCamera => getString('photos_camera');
  String get photosLocalNote => getString('photos_local_note');
  String get photosDelete => getString('photos_delete');
  String get photosEmpty => getString('photos_empty');
  String get scoreJudgeTitle => getString('score_judge_title');
  String get scoreJudgeDesc => getString('score_judge_desc');
  String get scoreJudgeField => getString('score_judge_field');
  String get scoreJudgeHint => getString('score_judge_hint');
  String scoreJudgeLabel(String name) =>
      getString('score_judge_label').replaceAll('{name}', name);
  String get scoreDuration => getString('score_duration');
  String get scoreWithdraw => getString('score_withdraw');
  String get scoreWithdrawTitle => getString('score_withdraw_title');
  String scoreWithdrawBody(String name) =>
      getString('score_withdraw_body').replaceAll('{name}', name);
  String get scoreWithdrew => getString('score_withdrew');
  String scoreWithdrawDone(String name) =>
      getString('score_withdraw_done').replaceAll('{name}', name);
  String get scoreGroupsTitle => getString('score_groups_title');
  String get scoreGroupsDesc => getString('score_groups_desc');
  String scoreGroupsCount(int count) =>
      getString('score_groups_count').replaceAll('{count}', '$count');
  String get scoreGroupsAdd => getString('score_groups_add');
  String get scoreGroupsRemove => getString('score_groups_remove');
  String get scoreGroupsNeedTwo => getString('score_groups_need_two');
  String scoreGroupLabel(int index) =>
      getString('score_group_label').replaceAll('{index}', '$index');
  String scoreGroupRoundPreview(int points) =>
      getString('score_group_round_preview').replaceAll('{points}', '$points');
  String get scoreCustomCategories => getString('score_custom_categories');
  String get scoreCustomAdd => getString('score_custom_add');
  String get scoreCustomEdit => getString('score_custom_edit');
  String get scoreCustomName => getString('score_custom_name');
  String get scoreCustomPointsPerUnit =>
      getString('score_custom_points_per_unit');
  String get scoreCustomPointsHint => getString('score_custom_points_hint');
  String get scoreCustomRequired => getString('score_custom_required');
  String get scoreCustomEmpty => getString('score_custom_empty');
  String get scoreCustomNameRequired => getString('score_custom_name_required');
  String get scoreCustomPointsInvalid =>
      getString('score_custom_points_invalid');
  String scoreCustomUnitPoints(int points) =>
      getString('score_custom_unit_points').replaceAll('{points}', '$points');
  String get scoreTemplatesTitle => getString('score_templates_title');
  String get scoreTemplateTicket => getString('score_template_ticket');
  String get scoreTemplateCarcassonne =>
      getString('score_template_carcassonne');
  String scoreTtrLabel(String id) => getString('score_ttr_$id');
  String scoreCarcLabel(String id) => getString('score_carc_$id');
  String get scoreCardsLabel => getString('score_cards_label');
  String get scoreCardsHint => getString('score_cards_hint');
  String get scoreCardsInvalid => getString('score_cards_invalid');
  String get scoreCardsBust => getString('score_cards_bust');
  String get scoreRuleFromGame => getString('score_rule_from_game');
  String get cardScan => getString('card_scan');
  String get cardScanTitle => getString('card_scan_title');
  String cardScanTotal(int points) =>
      getString('card_scan_total').replaceAll('{points}', '$points');
  String get cardScanApply => getString('card_scan_apply');
  String get cardScanRetry => getString('card_scan_retry');
  String get cardScanNoCards => getString('card_scan_no_cards');
  String get cardScanError => getString('card_scan_error');
  String get cardScanUnavailable => getString('card_scan_unavailable');
  String cardScanCardPoints(String card, int points) =>
      getString('card_scan_card_points')
          .replaceAll('{card}', card)
          .replaceAll('{points}', '$points');
  String cardScanMultiply(String card) =>
      getString('card_scan_double').replaceAll('{card}', card);
  String get cardScanFlip7Bonus => getString('card_scan_flip7_bonus');
  String get cardScanRemoveCard => getString('card_scan_remove_card');
  String cardScanDivide(String card) =>
      getString('card_scan_divide').replaceAll('{card}', card);
  String get cardScanFormulaTitle => getString('card_scan_formula_title');
  String cardScanFormulaName(String id) => getString('card_scan_formula_$id');
  String get cardScanRoundDown => getString('card_scan_round_down');
  String get cardScanRoundUp => getString('card_scan_round_up');
  String get cardScanCustomFormula => getString('card_scan_custom_formula');
  String get cardScanCustomHint => getString('card_scan_custom_hint');
  String get cardScanCustomInvalid => getString('card_scan_custom_invalid');
  String get cardScanPhoto => getString('card_scan_photo');
  String get cardScanCardsTitle => getString('card_scan_cards_title');
  String get cardScanManualHint => getString('card_scan_manual_hint');
  String get cardScanAddCard => getString('card_scan_add_card');
  String get cardScanAdd => getString('card_scan_add');
  String get cardScanCardValue => getString('card_scan_card_value');
  String get cardScanCardType => getString('card_scan_card_type');
  String get cardScanChangeType => getString('card_scan_change_type');
  String get cardScanIncreaseValue => getString('card_scan_increase_value');
  String get cardScanDecreaseValue => getString('card_scan_decrease_value');
  String cardScanKind(String id) => getString('card_scan_kind_$id');
  String get cardScanQuickTitle => getString('card_scan_quick_title');
  String get cardScanQuickAdd => getString('card_scan_quick_add');
  String get cardScanQuickSubtract => getString('card_scan_quick_subtract');
  String get cardScanQuickMultiply => getString('card_scan_quick_multiply');
  String get cardScanQuickDivide => getString('card_scan_quick_divide');
  String get cardScanResetFormula => getString('card_scan_reset_formula');
  String get scoreCalculator => getString('score_calculator');
  String get scoreCalculatorTitle => getString('score_calculator_title');
  String get scoreCalculatorBasic => getString('score_calculator_basic');
  String get scoreCalculatorAdvanced => getString('score_calculator_advanced');
  String get scoreCalculatorFormula => getString('score_calculator_formula');
  String get scoreCalculatorHintBasic =>
      getString('score_calculator_hint_basic');
  String get scoreCalculatorHintAdvanced =>
      getString('score_calculator_hint_advanced');
  String get scoreCalculatorInvalid => getString('score_calculator_invalid');
  String scoreCalculatorResult(int value) =>
      getString('score_calculator_result').replaceAll('{value}', '$value');
  String get scoreCalculatorApply => getString('score_calculator_apply');
  String get scoreCalculatorClear => getString('score_calculator_clear');
  String get scoreCalculatorBackspace =>
      getString('score_calculator_backspace');
  String get scoreCalculatorClose => getString('score_calculator_close');
  String get scoreCalculatorBasicHint =>
      getString('score_calculator_basic_hint');
  String get scoreCalculatorAdvancedHint =>
      getString('score_calculator_advanced_hint');
  String get scoreCalculatorPercentHint =>
      getString('score_calculator_percent_hint');
  String get scoreCalculatorHelp => getString('score_calculator_help');
  String get scoreCalculatorHelpTitle =>
      getString('score_calculator_help_title');
  String get scoreCalculatorHelpBasicTitle =>
      getString('score_calculator_help_basic_title');
  String get scoreCalculatorHelpBasic =>
      getString('score_calculator_help_basic');
  String get scoreCalculatorHelpAdvancedTitle =>
      getString('score_calculator_help_advanced_title');
  String get scoreCalculatorHelpAdvanced =>
      getString('score_calculator_help_advanced');
  String get scoreCalculatorHelpPercentTitle =>
      getString('score_calculator_help_percent_title');
  String get scoreCalculatorHelpPercentIntro =>
      getString('score_calculator_help_percent_intro');
  String get scoreCalculatorHelpPercentMultiply =>
      getString('score_calculator_help_percent_multiply');
  String get scoreCalculatorHelpPercentAdd =>
      getString('score_calculator_help_percent_add');
  String get scoreCalculatorHelpPercentSubtract =>
      getString('score_calculator_help_percent_subtract');
  String get scoreCalculatorHelpPercentAlone =>
      getString('score_calculator_help_percent_alone');
  String get scoreCalculatorHelpClose =>
      getString('score_calculator_help_close');
  String scoreCategoryLabel(String id) => switch (id) {
    'settlement' => getString('score_cat_settlement'),
    'city' => getString('score_cat_city'),
    'vp_card' => getString('score_cat_vp_card'),
    'longest_road' => getString('score_cat_longest_road'),
    'largest_army' => getString('score_cat_largest_army'),
    _ => id,
  };
  String scoreRoundPreview(int points) =>
      getString('score_round_preview').replaceAll('{points}', '$points');
  String get scoreOutsideCollection => getString('score_outside_collection');
  String get scoreOutsideHint => getString('score_outside_hint');
  String get scoreOutsideDetail => getString('score_outside_detail');
  String get scorePlayedOutsideTitle => getString('score_played_outside_title');
  String get scoreAddToCollection => getString('score_add_to_collection');
  String scoreAddedToCollection(String name) =>
      getString('score_added_to_collection').replaceAll('{name}', name);
  String get scoreMatchSaved => getString('score_match_saved');
  String get scoreShareLive => getString('score_share_live');
  String get scoreShareUnsupported => getString('score_share_unsupported');
  String get scoreShareTitle => getString('score_share_title');
  String get scoreShareDesc => getString('score_share_desc');
  String get scoreShareCopy => getString('score_share_copy');
  String get scoreShareCopied => getString('score_share_copied');
  String get scoreShareCopyFailed => getString('score_share_copy_failed');
  String get scoreShareStop => getString('score_share_stop');
  String get scoreShareError => getString('score_share_error');
  String get scoreSharePageLive => getString('score_share_page_live');
  String get scoreSharePageFinished => getString('score_share_page_finished');
  String get scoreSharePageRound => getString('score_share_page_round');
  String get scoreSharePageWinner => getString('score_share_page_winner');
  String get scoreSharePageTargetReached =>
      getString('score_share_page_target_reached');
  String get scoreSharePageLastRound =>
      getString('score_share_page_last_round');
  String get scoreSharePageHistory => getString('score_share_page_history');
  String get scoreSharePageWaiting => getString('score_share_page_waiting');
  String get scoreSharePageTarget => getString('score_share_page_target');
  String get scoreSharePageGroup => getString('score_share_page_group');
  String get scoreSharePageSuggestTitle =>
      getString('score_share_page_suggest_title');
  String get scoreSharePageSuggestHint =>
      getString('score_share_page_suggest_hint');
  String get scoreSharePageSuggestWho =>
      getString('score_share_page_suggest_who');
  String get scoreSharePageSuggestPoints =>
      getString('score_share_page_suggest_points');
  String get scoreSharePageSuggestSend =>
      getString('score_share_page_suggest_send');
  String get scoreSharePageSuggestSent =>
      getString('score_share_page_suggest_sent');
  String get scoreSharePageSuggestError =>
      getString('score_share_page_suggest_error');
  String get scoreSuggestionsTitle => getString('score_suggestions_title');
  String get scoreSuggestionsHint => getString('score_suggestions_hint');
  String get scoreSuggestionApprove => getString('score_suggestion_approve');
  String get scoreSuggestionReject => getString('score_suggestion_reject');
  String get scoreSuggestionEditTitle =>
      getString('score_suggestion_edit_title');
  String scoreSuggestedPoints(int points) =>
      getString('score_suggested_points')
          .replaceAll('{points}', points > 0 ? '+$points' : '$points');

  String get scoreJoinTitle => getString('score_join_title');
  String get scoreJoinHint => getString('score_join_hint');
  String get scoreJoinLink => getString('score_join_link');
  String get scoreJoinScan => getString('score_join_scan');
  String get scoreJoinConnect => getString('score_join_connect');
  String get scoreJoinWho => getString('score_join_who');
  String get scoreJoinEnter => getString('score_join_enter');
  String get scoreJoinError => getString('score_join_error');
  String get scoreGuestRoleViewer => getString('score_guest_role_viewer');
  String get scoreGuestRoleSuggester => getString('score_guest_role_suggester');
  String get scoreGuestRoleEditor => getString('score_guest_role_editor');
  String scoreGuestYouAre(String name, String role) =>
      getString('score_guest_you_are')
          .replaceAll('{name}', name)
          .replaceAll('{role}', role);
  String get scoreGuestHostDecides => getString('score_guest_host_decides');
  String get scoreGuestLaunchRound => getString('score_guest_launch_round');
  String get scoreGuestRoundLaunched => getString('score_guest_round_launched');
  String get scoreGuestStaleRound => getString('score_guest_stale_round');
  String get scoreGuestRevoked => getString('score_guest_revoked');
  String get scoreGuestLeave => getString('score_guest_leave');
  String get scoreGuestSaveCopy => getString('score_guest_save_copy');
  String get scoreGuestSavedCopy => getString('score_guest_saved_copy');
  String get scoreGuestMapPeople => getString('score_guest_map_people');
  String get scoreGuestImportNew => getString('score_guest_import_new');
  String get scoreGuestsTitle => getString('score_guests_title');
  String get scoreGuestsEmpty => getString('score_guests_empty');
  String get scoreGuestRevoke => getString('score_guest_revoke');
  String get scoreShareDescApp => getString('score_share_desc_app');

  String get people => getString('people');
  String get peopleDesc => getString('people_desc');
  String wizardStep(int step, int total) =>
      getString('wizard_step')
          .replaceAll('{step}', '$step')
          .replaceAll('{total}', '$total');
  String get wizardWhoPlays => getString('wizard_who_plays');
  String get wizardGameMode => getString('wizard_game_mode');
  String get wizardReview => getString('wizard_review');
  String get wizardContinue => getString('wizard_continue');
  String get wizardBack => getString('wizard_back');
  String selectedCount(int count) =>
      getString('selected_count').replaceAll('{count}', '$count');
  String get addPerson => getString('add_person');
  String get personName => getString('person_name');
  String get personOptions => getString('person_options');
  String get managePeople => getString('manage_people');
  String get personPhotoTitle => getString('person_photo_title');
  String get changePhoto => getString('change_photo');
  String get randomIcon => getString('random_icon');
  String get chooseFromGallery => getString('choose_from_gallery');
  String get takePhoto => getString('take_photo');
  String get removePhoto => getString('remove_photo');
  String get editName => getString('edit_name');
  String get removePerson => getString('remove_person');
  String get viewProfile => getString('view_profile');
  String removePersonTitle(String name) =>
      getString('remove_person_title').replaceAll('{name}', name);
  String removePersonBody(String name) =>
      getString('remove_person_body').replaceAll('{name}', name);
  String removePersonOwnerBody(String name) =>
      getString('remove_person_owner_body').replaceAll('{name}', name);
  String personRemoved(String name) =>
      getString('person_removed').replaceAll('{name}', name);
  String get youBadge => getString('you_badge');
  String get thisIsMe => getString('this_is_me');
  String get thisIsMeDesc => getString('this_is_me_desc');
  String get andWord => getString('and_word');
  String get modeTargetCardTitle => getString('mode_target_card_title');
  String modeTargetCardDesc(int target) =>
      getString('mode_target_card_desc').replaceAll('{target}', '$target');
  String get modeFreeCardTitle => getString('mode_free_card_title');
  String get modeFreeCardDesc => getString('mode_free_card_desc');
  String reviewSummaryTarget(String game, String players, int target) =>
      getString('review_summary_target')
          .replaceAll('{game}', game)
          .replaceAll('{players}', players)
          .replaceAll('{target}', '$target');
  String reviewSummaryFree(String game, String players) =>
      getString('review_summary_free')
          .replaceAll('{game}', game)
          .replaceAll('{players}', players);
  String get seatOrder => getString('seat_order');
  String get seatOrderHint => getString('seat_order_hint');
  String personMatchesWins(int matches, int wins) =>
      getString('person_matches_wins')
          .replaceAll('{matches}', '$matches')
          .replaceAll('{wins}', '$wins');
  String get personNoMatches => getString('person_no_matches');
  String get profileMatches => getString('profile_matches');
  String get profileWinRate => getString('profile_win_rate');
  String get profilePodiums => getString('profile_podiums');
  String get profileBestScore => getString('profile_best_score');
  String get profileAverage => getString('profile_average');
  String get profileStreak => getString('profile_streak');
  String get profileByGame => getString('profile_by_game');
  String get profileHistory => getString('profile_history');
  String get profileEmpty => getString('profile_empty');
  String profileGameLine(int matches, int wins, int best) =>
      getString('profile_game_line')
          .replaceAll('{matches}', '$matches')
          .replaceAll('{wins}', '$wins')
          .replaceAll('{best}', '$best');
  String placementLabel(int placement) =>
      getString('placement_label').replaceAll('{placement}', '$placement');
  String pointsLabel(int points) =>
      getString('points_label').replaceAll('{points}', '$points');
  String get lastConfigApplied => getString('last_config_applied');
  String get playRecorded => getString('play_recorded');

  String get selectDice => getString('select_dice');
  String get selectDiceDesc => getString('select_dice_desc');
  String get noDiceSelected => getString('no_dice_selected');
  String get yourPool => getString('your_pool');
  String get rollResult => getString('roll_result');
  String get roll => getString('roll');
  String get rollDice => getString('roll_dice');
  String get rolling => getString('rolling');
  String get total => getString('total');
  String get shakeToRoll => getString('shake_to_roll');
  String get newChallenge => getString('new_challenge');
  String get minPlayers => getString('min_players');
  String get maxPlayers => getString('max_players');
  String get removeCover => getString('remove_cover');
  String get searchWhereToBuy => getString('search_where_to_buy');
  String get addToWishlist => getString('add_to_wishlist');
  String get alreadyOnWishlist => getString('already_on_wishlist');
  String get addedToWishlist => getString('added_to_wishlist');
  String get buildNumber => getString('build_number');
  String get sessionTimer => getString('session_timer');
  String get sessionStart => getString('session_start');
  String get sessionPause => getString('session_pause');
  String get sessionReset => getString('session_reset');
  String get sessionFinish => getString('session_finish');
  String get sessionSaved => getString('session_saved');
  String get lastSession => getString('last_session');

  // Cover Search Screen
  String get searchCovers => getString('search_covers');
  String get searchCoversHint => getString('search_covers_hint');
  String get coverSearchNoResults => getString('cover_search_no_results');
  String get coverSearchNoResultsDesc =>
      getString('cover_search_no_results_desc');
  String get coverSearchError => getString('cover_search_error');
  String get coverSearchErrorDesc => getString('cover_search_error_desc');
  String get coverSearchBusy => getString('cover_search_busy');
  String get coverSearchBusyDesc => getString('cover_search_busy_desc');
  String get openSource => getString('open_source');
  String get notFoundTitle => getString('not_found_title');
  String get notFoundMessage => getString('not_found_message');
  String get backToCollection => getString('back_to_collection');
  String get startupErrorTitle => getString('startup_error_title');
  String get startupErrorMessage => getString('startup_error_message');
  String get retry => getString('retry');
  String get refresh => getString('refresh');
  String get gameName => getString('game_name');
  String get enterGameName => getString('enter_game_name');
  String get imageUrl => getString('image_url');
  String get purchaseLink => getString('purchase_link');
  String get price => getString('price');
  String get editWishlistItem => getString('edit_wishlist_item');
  String get saveChanges => getString('save_changes');
  String get createdAt => getString('created_at');
  String get pleaseEnterGameName => getString('please_enter_game_name');
  String get pleaseEnterGameTitle => getString('please_enter_game_title');
  String get invalidUrl => getString('invalid_url');
  String get invalidPrice => getString('invalid_price');
  String get searchOnline => getString('search_online');
  String get uploadImage => getString('upload_image');
  String addedOn(String date) =>
      getString('added_on').replaceAll('{date}', date);
  String get couldNotOpenLink => getString('could_not_open_link');
  String get reset => getString('reset');
  String get start => getString('start');
  String get playAgainLabel => getString('play_again_label');
  String get fingerWinner => getString('finger_winner');
  String removeDie(int sides) =>
      getString('remove_die').replaceAll('{sides}', '$sides');
  String get wishlistLongPressHint => getString('wishlist_long_press_hint');
  String get defaultUserName => getString('default_user_name');
  String get coverSearchIdle => getString('cover_search_idle');
  String get coverSearchIdleDesc => getString('cover_search_idle_desc');
  String rankingGameSubtitle(int plays, int percent) =>
      getString('ranking_game_subtitle')
          .replaceAll('{plays}', playsCount(plays))
          .replaceAll('{percent}', '$percent');
  String activityLastDays(int days) =>
      getString('activity_last_days').replaceAll('{days}', '$days');
  String activitySummary(int plays, int days) =>
      getString('activity_summary')
          .replaceAll('{plays}', playsCount(plays))
          .replaceAll('{days}', '$days');
  String lastPlayedOn(String date) =>
      getString('last_played_on').replaceAll('{date}', date);

  /// Locale-aware decimal with up to [fractionDigits] decimals,
  /// trimming trailing zeros (`4.0` → `4`, `4.5` → `4,5` in pt/es).
  String formatDecimal(double value, {int fractionDigits = 1}) {
    final fixed = value.toStringAsFixed(fractionDigits);
    final trimmed = fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
    return _intlLocale == 'en' ? trimmed : trimmed.replaceAll('.', ',');
  }

  String rankLabel(int index) => switch (index) {
    0 => getString('rank_first'),
    1 => getString('rank_second'),
    2 => getString('rank_third'),
    _ => '',
  };

  /// Display label for a stored category value (P1-41). The stored
  /// value itself never changes. Known categories are matched
  /// case/accent-insensitively and through their pt/es names, so a
  /// backup written in another locale (`Estratégia`, `strategy`,
  /// `COOP`) still displays localized instead of leaking the raw
  /// stored string. Empty/placeholder values (catalog games are
  /// stored with `''`) read as "No category"; a genuinely custom
  /// category is humanized (`deck_building` → `Deck building`) but
  /// otherwise shown as the user wrote it.
  String categoryLabel(String value) {
    final trimmed = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    // P2-13: matching goes through the shared category
    // normalization, so the label, the chip list and the filter
    // all agree on what "the same category" means.
    final key = _categoryKeys[categoryKey(trimmed)];
    if (key != null) return getString(key);
    if (trimmed.isEmpty ||
        _unknownPlaceholders.contains(trimmed.toLowerCase())) {
      return getString('category_none');
    }
    final humanized = trimmed.replaceAll('_', ' ');
    // Only capitalize an all-lowercase value: "Sci-Fi" and "Custom"
    // keep the casing the user chose.
    if (humanized == humanized.toLowerCase()) {
      return '${humanized[0].toUpperCase()}${humanized.substring(1)}';
    }
    return humanized;
  }

  /// Canonical category key (see `categoryKey`) → translation key.
  /// Locale variants (`Estratégia`, `festa`, `COOP`) already fold
  /// to the canonical key, so only canonical entries live here.
  static const _categoryKeys = <String, String>{
    'strategy': 'category_strategy',
    'party': 'category_party',
    'euro': 'category_euro',
    'solo': 'category_solo',
    'co-op': 'category_coop',
    'abstract': 'category_abstract',
    'family': 'category_family',
    // The filter chips pass the localized "All" label through this
    // same label builder; keep it stable in every locale.
    'all': 'all',
    'todos': 'all',
  };

  /// Stored placeholder values that mean "unknown" in the catalog /
  /// backup data and must never reach the UI as-is.
  static const _unknownPlaceholders = {
    'unknown',
    'none',
    'null',
    'n/a',
    'na',
    '-',
    '--',
    'not specified',
    'not stated',
  };

  /// Message shown when results came from a shortened version of the query.
  String coverSearchRelaxed(String query) =>
      getString('cover_search_relaxed').replaceAll('{query}', query);

  // Bottom bar (short labels that never truncate) + collection filters
  String get tabCollection => getString('tab_collection');
  String get tabRandomizer => getString('tab_randomizer');
  String get tabWishlist => getString('tab_wishlist');
  String get tabTools => getString('tab_tools');
  String get tabScore => getString('tab_score');
  String get scoreHistoryTitle => getString('score_history_title');
  String get scoreHistorySearch => getString('score_history_search');
  String get scoreHistoryEmpty => getString('score_history_empty');
  String get scoreHistoryNoResults => getString('score_history_no_results');
  String get scoreHistoryAll => getString('score_history_all');
  String get scoreHistoryFinished => getString('score_history_finished');
  String get scoreHistoryAbandoned => getString('score_history_abandoned');
  String get scoreHistoryDateFilter => getString('score_history_date_filter');
  String get scoreHistoryGameFilter => getString('score_history_game_filter');
  String get scoreHistoryDateTitle => getString('score_history_date_title');
  String get scoreHistoryGameTitle => getString('score_history_game_title');
  String get scoreHistoryYear => getString('score_history_year');
  String get scoreHistoryMonth => getString('score_history_month');
  String get scoreHistoryDateAll => getString('score_history_date_all');
  String get scoreHistoryYearAll => getString('score_history_year_all');
  String get scoreHistoryMonthAll => getString('score_history_month_all');
  String get scoreHistoryClearFilters =>
      getString('score_history_clear_filters');
  String get scoreHistoryApply => getString('score_history_apply');
  String get scoreHistoryGameAll => getString('score_history_game_all');
  String get scoreMatchOptions => getString('score_match_options');
  String get scoreLatestMatches => getString('score_latest_matches');
  String get scoreNewMatch => getString('score_new_match');
  String get scoreHomeSubtitle => getString('score_home_subtitle');
  String get scoreHelpTooltip => getString('score_help_tooltip');
  String get scoreEmptyTitle => getString('score_empty_title');
  String get scoreEmptyBody => getString('score_empty_body');
  String get scoreHowTitle => getString('score_how_title');
  String get scoreHow1 => getString('score_how_1');
  String get scoreHow2 => getString('score_how_2');
  String get scoreHow3 => getString('score_how_3');
  String get scoreHistoryHeading => getString('score_history_heading');
  String get scoreHistorySubtitle => getString('score_history_subtitle');
  String get scoreSeeAllF => getString('score_see_all_f');
  String get scoreInProgress => getString('score_in_progress');
  String scoreRoundOf(int round, int total) =>
      getString('score_round_of')
          .replaceAll('{round}', '$round')
          .replaceAll('{total}', '$total');
  String scorePlayersCount(int count) =>
      getString('score_players_count').replaceAll('{count}', '$count');
  String scoreAgo(DateTime from, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(from);
    if (diff.inMinutes < 60) {
      return getString('score_ago_minutes')
          .replaceAll('{count}', '${diff.inMinutes < 1 ? 1 : diff.inMinutes}');
    }
    if (diff.inHours < 24) {
      return getString('score_ago_hours')
          .replaceAll('{count}', '${diff.inHours}');
    }
    return getString('score_ago_days').replaceAll('{count}', '${diff.inDays}');
  }

  String scorePointsShort(int points) =>
      getString('score_points_short').replaceAll('{points}', '$points');
  String get scoreEditGame => getString('score_edit_game');
  String get scoreEditGameHint => getString('score_edit_game_hint');
  String get scoreEditGameFree => getString('score_edit_game_free');
  String get scoreEditGameCollection => getString('score_edit_game_collection');
  String get scoreEditGameSaved => getString('score_edit_game_saved');
  String get scoreEditMatch => getString('score_edit_match');
  String get scoreDeleteMatch => getString('score_delete_match');
  String get scoreDeleteMatchTitle => getString('score_delete_match_title');
  String get scoreDeleteMatchBody => getString('score_delete_match_body');
  String get scoreDeleteMatchDone => getString('score_delete_match_done');
  String get scoreEditMatchSaved => getString('score_edit_match_saved');
  String get scoreMatchDate => getString('score_match_date');
  String get scoreMatchPlayers => getString('score_match_players');
  String get scoreMatchAddPlayer => getString('score_match_add_player');
  String get scoreMatchRoundPoints => getString('score_match_round_points');
  String get scoreMatchAudit => getString('score_match_audit');
  String get scoreMatchAuditEmpty => getString('score_match_audit_empty');
  String get scoreMatchEdited => getString('score_match_edited');
  String get friendsGames => getString('friends_games');
  String get friendsAddGame => getString('friends_add_game');
  String get friendsOwner => getString('friends_owner');
  String get friendsOwnerHint => getString('friends_owner_hint');
  String friendsOwnedBy(String name) =>
      getString('friends_owned_by').replaceAll('{name}', name);
  String get friendsEmpty => getString('friends_empty');
  String get friendsAlreadyPlayed => getString('friends_already_played');
  String get friendsNeverPlayed => getString('friends_never_played');
  String get friendsAllOwners => getString('friends_all_owners');
  String get tabSettings => getString('tab_settings');
  String get tools => getString('tools');
  String get toolsSubtitle => getString('tools_subtitle');
  String get wishlistDesc => getString('wishlist_desc');
  String get filters => getString('filters');
  String get whatToPlayNow => getString('what_to_play_now');
  String upToComplexity(String n) =>
      getString('up_to_complexity').replaceAll('{n}', n);
  String get notPlayedFor => getString('not_played_for');
  String monthsCount(int n) =>
      getString('months_count').replaceAll('{n}', '$n');
  String get homeShelf => getString('home_shelf');
  String get homeHeroTitle => getString('home_hero_title');
  String get homePlayNow => getString('home_play_now');
  String homeNeverPlayed(int n) =>
      getString('home_never_played').replaceAll('{n}', '$n');
  String homeDusty(int n) => getString('home_dusty').replaceAll('{n}', '$n');
  String get greetingMorning => getString('greeting_morning');
  String get greetingAfternoon => getString('greeting_afternoon');
  String get greetingEvening => getString('greeting_evening');
  String get yourCollection => getString('your_collection');
  String gamesOnShelf(int n) => n == 1
      ? getString('games_on_shelf_one')
      : getString('games_on_shelf').replaceAll('{n}', '$n');
  String get neverPlayedLabel => getString('never_played_label');
  String get dustyLabel => getString('dusty_label');
  String get playNowSubtitle => getString('play_now_subtitle');
  String peopleCount(int n) =>
      getString('people_count').replaceAll('{n}', '$n');
  String get complexityLight => getString('complexity_light');
  String get complexityModerate => getString('complexity_moderate');
  String get complexityChallenging => getString('complexity_challenging');
  String levelSelected(int n) =>
      getString('level_selected').replaceAll('{n}', '$n');
  String get notPlayed3Months => getString('not_played_3_months');
  String get notPlayed3MonthsSub => getString('not_played_3_months_sub');
  String get onlyOwned => getString('only_owned');
  String get onlyOwnedSub => getString('only_owned_sub');
  String playNowTip(int players, int minutes, int count) =>
      getString('play_now_tip')
          .replaceAll('{players}', '$players')
          .replaceAll('{minutes}', '$minutes')
          .replaceAll('{count}', '$count');
  String get showGames => getString('show_games');
  String wishlistSaved(int n) => n == 1
      ? getString('wishlist_saved_one')
      : getString('wishlist_saved').replaceAll('{n}', '$n');
  String get upToPrice200 => getString('up_to_price_200');
  String get wishlistTotal => getString('wishlist_total');
  String wishlistTotalIn(int n) => n == 1
      ? getString('wishlist_total_in_one')
      : getString('wishlist_total_in').replaceAll('{n}', '$n');
  String get gridView => getString('grid_view');
  String get listView => getString('list_view');
  String get priority => getString('priority');
  String get priorityHigh => getString('priority_high');
  String get priorityNormal => getString('priority_normal');
  String get priorityLow => getString('priority_low');
  String get sortPriority => getString('sort_priority');
  String get playersAtTable => getString('players_at_table');
  String get maxDuration => getString('max_duration');
  String upToMinutes(int n) =>
      getString('up_to_minutes').replaceAll('{n}', '$n');
  String get shelfState => getString('shelf_state');
  String get recentlyAdded => getString('recently_added');
  String gamesFound(int n) => getString('games_found').replaceAll('{n}', '$n');
  String get rankingDesc => getString('ranking_desc');
  String get recordedWin => getString('recorded_win');
  String get recordedLoss => getString('recorded_loss');

  String gamesAvailableCount(int count) =>
      '$count ${count == 1 ? gameAvailable : gamesAvailable}';

  /// "3-4 jogadores" / "1 jogador" for a stored player-range label
  /// (P1-40). Stored values come from manual registration (`3-4`),
  /// the catalog (`2 a 4`, `2+`, `1-8 (best with 4-6)`, the `2-99`
  /// open-ended sentinel) and old backups, so the label is parsed
  /// and rebuilt localized instead of appending "jogadores" to the
  /// raw string. Unknown/unparseable values return `''` so callers
  /// omit them rather than leaking e.g. "Unknown jogadores".
  String playerRangeLabel(String range) {
    var value = range.trim().toLowerCase();
    if (value.isEmpty || _unknownPlaceholders.contains(value)) return '';
    // Drop trailing notes: "1-8 (best with 4-6)", "2 (standard duel)".
    value = value.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();
    // Drop a unit the value already carries: "3-4 jogadores".
    value = value
        .replaceAll(
          RegExp(
            r'\s*(players?|jogadores?|jugadores?|teams?|equipes?|equipos?)$',
          ),
          '',
        )
        .trim();

    String counted(String label, int count) =>
        '$label ${count == 1 ? getString('player_one') : getString('players_many')}';

    // "até 4" / "up to 4" / "hasta 4" / "max 4".
    final upTo = RegExp(r'^(?:até|ate|up to|hasta|max\.?|máx\.?)\s*(\d+)$')
        .firstMatch(value);
    if (upTo != null) {
      final count = int.parse(upTo.group(1)!);
      if (count <= 0) return '';
      return getString(count == 1 ? 'players_up_to_one' : 'players_up_to_many')
          .replaceAll('{count}', '$count');
    }

    // "2", "2+", "3-4", "3–4", "2 a 4", "2 to 4", "4-20+".
    final match = RegExp(
      r'^(\d+)\s*(?:[-–—]|\ba\b|\bto\b|\bor\b|\bou\b|\bo\b)\s*(\d+)(\+)?$|^(\d+)(\+)?$',
    ).firstMatch(value);
    if (match == null) return '';

    if (match.group(4) != null) {
      final count = int.parse(match.group(4)!);
      if (count <= 0) return '';
      return counted(
        '$count${match.group(5) ?? ''}',
        count == 1 && match.group(5) == null ? 1 : 2,
      );
    }

    var min = int.parse(match.group(1)!);
    var max = int.parse(match.group(2)!);
    if (min > max) (min, max) = (max, min);
    if (max <= 0) return '';
    if (min <= 0) {
      return getString(max == 1 ? 'players_up_to_one' : 'players_up_to_many')
          .replaceAll('{count}', '$max');
    }
    // The catalog writes an open-ended maximum as 99/100.
    if (max >= 99) return counted('$min+', 2);
    if (min == max && match.group(3) == null) {
      return counted('$min', min);
    }
    return counted('$min-$max${match.group(3) ?? ''}', 2);
  }

  /// Relative last-played label, fully localized with singular/plural.
  String playedAgo(DateTime date, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(date);
    if (diff.inDays >= 30) {
      final months = (diff.inDays / 30).floor();
      return months == 1
          ? getString('played_month_ago')
          : getString('played_months_ago').replaceAll('{count}', '$months');
    }
    if (diff.inDays >= 1) {
      return diff.inDays == 1
          ? getString('played_day_ago')
          : getString('played_days_ago')
                .replaceAll('{count}', '${diff.inDays}');
    }
    if (diff.inHours >= 1) {
      return diff.inHours == 1
          ? getString('played_hour_ago')
          : getString('played_hours_ago')
                .replaceAll('{count}', '${diff.inHours}');
    }
    return getString('played_recently');
  }

  /// Locale handed to `intl`: the app language when supported,
  /// English otherwise.
  String get _intlLocale => supportedLanguageCodes.contains(locale.languageCode)
      ? locale.languageCode
      : 'en';

  /// Runs an `intl` [format], falling back to [fallback] when the
  /// locale data has not been initialized. In the app the
  /// `flutter_localizations` delegates initialize it; unit tests and
  /// the pre-settings splash may not have, and a date must never
  /// crash (or leak another locale) because of that.
  String _intlOrFallback(String Function() format, String Function() fallback) {
    try {
      return format();
    } on Object {
      return fallback();
    }
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// Numeric short date in locale order: `21/12/2026` (pt/es),
  /// `12/21/2026` (en). Also the [formatDate] fallback.
  String _numericDate(DateTime date) => _intlLocale == 'en'
      ? '${_two(date.month)}/${_two(date.day)}/${date.year}'
      : '${_two(date.day)}/${_two(date.month)}/${date.year}';

  /// Medium date in the app locale (P1-39): "21 de dez. de 2026",
  /// "Dec 21, 2026", "21 dic 2026". The one helper every screen
  /// uses instead of hand-building `dd/mm/yyyy` strings.
  String formatDate(DateTime date) => _intlOrFallback(
    () => DateFormat.yMMMd(_intlLocale).format(date),
    () => _numericDate(date),
  );

  /// Compact date + time in the app locale (P1-39), for history
  /// rows: "20/12/2026 09:30" (pt/es), "12/20/2026 9:30 AM" (en).
  String formatDateTime(DateTime date) => _intlOrFallback(
    () => DateFormat(
      _intlLocale == 'en' ? 'MM/dd/yyyy h:mm a' : 'dd/MM/yyyy HH:mm',
      _intlLocale,
    ).format(date),
    () {
      if (_intlLocale != 'en') {
        return '${_numericDate(date)} ${_two(date.hour)}:${_two(date.minute)}';
      }
      final hour12 = date.hour % 12 == 0 ? 12 : date.hour % 12;
      final period = date.hour < 12 ? 'AM' : 'PM';
      return '${_numericDate(date)} $hour12:${_two(date.minute)} $period';
    },
  );

  /// Weekday name in the app locale, capitalized ("Sábado", never
  /// "Saturday" in Portuguese).
  String weekdayName(DateTime date) => _intlOrFallback(
    () {
      final name = DateFormat.EEEE(_intlLocale).format(date);
      return '${name[0].toUpperCase()}${name.substring(1)}';
    },
    () {
      const names = {
        'en': [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ],
        'pt': [
          'Segunda-feira',
          'Terça-feira',
          'Quarta-feira',
          'Quinta-feira',
          'Sexta-feira',
          'Sábado',
          'Domingo',
        ],
        'es': [
          'Lunes',
          'Martes',
          'Miércoles',
          'Jueves',
          'Viernes',
          'Sábado',
          'Domingo',
        ],
      };
      return (names[_intlLocale] ?? names['en']!)[date.weekday - 1];
    },
  );

  /// Uppercase month abbreviation in the app locale ("DEZ", not
  /// "DEC", in Portuguese).
  String monthAbbreviation(DateTime date) => _intlOrFallback(
    () =>
        DateFormat.MMM(_intlLocale)
            .format(date)
            .replaceAll('.', '')
            .toUpperCase(),
    () {
      const names = {
        'en': [
          'JAN',
          'FEB',
          'MAR',
          'APR',
          'MAY',
          'JUN',
          'JUL',
          'AUG',
          'SEP',
          'OCT',
          'NOV',
          'DEC',
        ],
        'pt': [
          'JAN',
          'FEV',
          'MAR',
          'ABR',
          'MAI',
          'JUN',
          'JUL',
          'AGO',
          'SET',
          'OUT',
          'NOV',
          'DEZ',
        ],
        'es': [
          'ENE',
          'FEB',
          'MAR',
          'ABR',
          'MAY',
          'JUN',
          'JUL',
          'AGO',
          'SEP',
          'OCT',
          'NOV',
          'DIC',
        ],
      };
      return (names[_intlLocale] ?? names['en']!)[date.month - 1];
    },
  );

  /// Play-time label for display (P1-40). Stored values mix the
  /// canonical `60m` (manual/catalog registration) with raw catalog
  /// labels (`45-60 minutes`, `1-2 h`, `10 minutes per player`,
  /// `Under 30 min`, `Not specified...`). The label is parsed and
  /// rebuilt in the short localized form (`60 min`, `45-60 min`,
  /// `1-2 h`, `10 min por jogador`, `< 30 min`); unknown or
  /// unparseable values return `''` so callers omit them instead of
  /// leaking raw English.
  String displayPlayTime(String? raw) {
    var value = raw?.trim().toLowerCase() ?? '';
    if (value.isEmpty || _unknownPlaceholders.contains(value)) return '';
    if (value.startsWith('not specified') ||
        value.startsWith('not stated') ||
        value.startsWith('scenario dependent')) {
      return '';
    }
    // Drop trailing notes: "60-1200 min (campaign)".
    value = value.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();

    // Localized qualifier: "... per player" / "... por sessão".
    String? qualifierKey;
    for (final (suffix, key) in const [
      ('per player', 'play_time_per_player'),
      ('por jogador', 'play_time_per_player'),
      ('por jugador', 'play_time_per_player'),
      ('per session', 'play_time_per_session'),
      ('por sessão', 'play_time_per_session'),
      ('por sesion', 'play_time_per_session'),
      ('por sesión', 'play_time_per_session'),
    ]) {
      if (value.endsWith(suffix)) {
        qualifierKey = key;
        value = value.substring(0, value.length - suffix.length).trim();
        break;
      }
    }

    // "Under 30 min" / "até 30 min" / "up to 30 min" → "< 30 min".
    var prefix = '';
    final under = RegExp(r'^(?:under|up to|até|ate|hasta|menos de|<)\s+')
        .firstMatch(value);
    if (under != null) {
      prefix = '< ';
      value = value.substring(under.end).trim();
    }

    String finish(String label) => qualifierKey == null
        ? '$prefix$label'
        : getString(qualifierKey).replaceAll('{time}', '$prefix$label');

    // "1h30" / "1h 30min" stays compact.
    final hoursMinutes = RegExp(r'^(\d+)\s*h\s*(\d{1,2})\s*(?:min|m)?$')
        .firstMatch(value);
    if (hoursMinutes != null) {
      final hours = int.parse(hoursMinutes.group(1)!);
      final minutes = int.parse(hoursMinutes.group(2)!);
      if (hours == 0 && minutes == 0) return '';
      return finish('${hours}h${_two(minutes)}');
    }

    // "60m", "60", "45-60 minutes", "20–40 min", "3.5-7 hours",
    // "240+ min".
    final match = RegExp(
      r'^(\d+(?:[.,]\d+)?)\s*(?:[-–—]\s*(\d+(?:[.,]\d+)?))?\s*(\+)?\s*'
      r'(m|min|mins|minute|minutes|minuto|minutos|h|hr|hrs|hour|hours|hora|horas)?$',
    ).firstMatch(value);
    if (match == null) return '';

    final first = _playTimeNumber(match.group(1)!);
    final second = match.group(2) == null
        ? null
        : _playTimeNumber(match.group(2)!);
    if (first == null || (match.group(2) != null && second == null)) {
      return '';
    }
    if (first.value == 0 && (second == null || second.value == 0)) {
      return '';
    }
    final unit = (match.group(4) ?? 'min').startsWith('h') ? 'h' : 'min';
    final range = second == null
        ? first.label
        : '${first.label}-${second.label}';
    return finish('$range${match.group(3) ?? ''} $unit');
  }

  /// Parses one play-time number and renders it with the locale
  /// decimal separator (`3.5` → `3,5` in pt/es). Null when invalid.
  ({double value, String label})? _playTimeNumber(String raw) {
    final value = double.tryParse(raw.replaceAll(',', '.'));
    if (value == null) return null;
    var label = value == value.truncateToDouble()
        ? '${value.toInt()}'
        : value
              .toString()
              .replaceAll(RegExp(r'0+$'), '')
              .replaceAll(RegExp(r'\.$'), '');
    if (_intlLocale != 'en') label = label.replaceAll('.', ',');
    return (value: value, label: label);
  }

  /// Catalog designer for display. Placeholder values from the base
  /// ("Unknown", "Uncredited", ...) are omitted instead of leaking
  /// English; "Traditional" is localized.
  String? displayDesigner(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    final lower = value.toLowerCase();
    if (lower == 'unknown' ||
        lower == 'none' ||
        lower.startsWith('uncredited')) {
      return null;
    }
    if (lower == 'traditional') return getString('designer_traditional');
    return value;
  }

  // Share collection + barcode scan
  String get shareCollection => getString('share_collection');
  String get shareCardTitle => getString('share_card_title');
  String shareCardTitleOf(String name) =>
      getString('share_card_title_of').replaceAll('{name}', name);
  String get gamesLabel => getString('games_label');
  String get shareButton => getString('share_button');
  String get currentPrice => getString('current_price');
  String get targetPrice => getString('target_price');
  String get priceAtTarget => getString('price_at_target');
  String get sortBestDeal => getString('sort_best_deal');
  String get priceHistory => getString('price_history');
  String get noPriceHistory => getString('no_price_history');
  String targetPriceValue(String price) =>
      getString('target_price_value').replaceAll('{price}', price);
  String get editUserName => getString('edit_user_name');
  String get userName => getString('user_name');
  String get userNameHint => getString('user_name_hint');
  String get clear => getString('clear');
  String get tapToEditName => getString('tap_to_edit_name');

  /// Localized share caption with correct singular/plural counts.
  String shareText(int games, int plays, int wins) =>
      getString('share_text')
          .replaceAll('{games}', gamesCount(games))
          .replaceAll('{plays}', playsCount(plays))
          .replaceAll('{wins}', winsCount(wins));
  String get shareCopiedFallback => getString('share_copied_fallback');
  String get shareEmptyTitle => getString('share_empty_title');
  String get shareEmptyDesc => getString('share_empty_desc');
  String get scoreShareResult => getString('score_share_result');
  String get scoreShareResultTitle => getString('score_share_result_title');
  String get scoreShareTabPhoto => getString('score_share_tab_photo');
  String get scoreShareTabVideo => getString('score_share_tab_video');
  String get scoreShareSharePhoto => getString('score_share_share_photo');
  String get scoreShareShareVideo => getString('score_share_share_video');
  String scoreShareGeneratingVideo(int percent) =>
      getString('score_share_generating_video')
          .replaceAll('{percent}', '$percent');
  String get scoreShareFinalizingVideo =>
      getString('score_share_finalizing_video');
  String get scoreShareChampion => getString('score_share_champion');
  String get scoreShareChampions => getString('score_share_champions');
  String get scoreShareRandomWinner => getString('score_share_random_winner');
  String get scoreShareFinalStandings =>
      getString('score_share_final_standings');
  String get scoreSharePointsLabel => getString('score_share_points_label');
  String scoreShareRounds(int count) => getString(
    count == 1 ? 'score_share_rounds_one' : 'score_share_rounds_many',
  ).replaceAll('{count}', '$count');
  String scoreShareMargin(int margin) =>
      getString('score_share_margin').replaceAll('{margin}', '$margin');
  String scoreShareMorePlayers(int count) =>
      getString('score_share_more_players').replaceAll('{count}', '$count');
  String get scoreShareFooter => getString('score_share_footer');
  String get scoreShareKicker => getString('score_share_kicker');
  String get scoreShareVideoCta => getString('score_share_video_cta');
  String scoreShareCaption(String winner, String game, int score) =>
      getString('score_share_caption')
          .replaceAll('{winner}', winner)
          .replaceAll('{game}', game)
          .replaceAll('{score}', '$score');
  String scoreShareCaptionTie(String winners, String game, int score) =>
      getString('score_share_caption_tie')
          .replaceAll('{winners}', winners)
          .replaceAll('{game}', game)
          .replaceAll('{score}', '$score');
  String scoreShareCaptionRandom(String winner, String game, int score) =>
      getString('score_share_caption_random')
          .replaceAll('{winner}', winner)
          .replaceAll('{game}', game)
          .replaceAll('{score}', '$score');
  String get scanBarcode => getString('scan_barcode');
  String get barcodeTitle => getString('barcode_title');
  String get barcodeHint => getString('barcode_hint');
  String get barcodeManualLabel => getString('barcode_manual_label');
  String get barcodeManualHint => getString('barcode_manual_hint');
  String get barcodeManualButton => getString('barcode_manual_button');
  String get barcodeInvalid => getString('barcode_invalid');
  String get barcodePermissionDenied => getString('barcode_permission_denied');
  String get barcodeCameraUnavailable =>
      getString('barcode_camera_unavailable');
  String get barcodeSearching => getString('barcode_searching');
  String barcodeFound(String name) =>
      getString('barcode_found').replaceAll('{name}', name);
  String barcodeNotFound(String code) =>
      getString('barcode_not_found').replaceAll('{code}', code);
  String get barcodeRegisterManually => getString('barcode_register_manually');

  String get addCategory => getString('add_category');
  String get newCategoryTitle => getString('new_category_title');
  String get categoryName => getString('category_name');
  String get categoryNameRequired => getString('category_name_required');
  String get friendsOwnerSuggestions => getString('friends_owner_suggestions');
  String get tabExpansions => getString('tab_expansions');
  String get expansionsTitle => getString('expansions_title');
  String get expansionsSubtitle => getString('expansions_subtitle');
  String get expansionsEmpty => getString('expansions_empty');
  String get expansionName => getString('expansion_name');
  String get expansionNotes => getString('expansion_notes');
  String get addExpansion => getString('add_expansion');
  String get expansionNameRequired => getString('expansion_name_required');
  String get deleteExpansionTitle => getString('delete_expansion_title');
  String deleteExpansionConfirm(String name) =>
      getString('delete_expansion_confirm').replaceAll('{name}', name);
  String get expansionAdded => getString('expansion_added');
  String get expansionRemoved => getString('expansion_removed');
  String get scoreCustomStepTitle => getString('score_custom_step_title');
  String get scoreCustomStepSubtitle => getString('score_custom_step_subtitle');
  String get scorePresetsTitle => getString('score_presets_title');
  String get scoreCustomizePreset => getString('score_customize_preset');
  String get scoreSavePreset => getString('score_save_preset');
  String get scorePresetName => getString('score_preset_name');
  String get scorePresetNameRequired => getString('score_preset_name_required');
  String scorePresetSaved(String name) =>
      getString('score_preset_saved').replaceAll('{name}', name);
  String get scorePresetSearch => getString('score_preset_search');
  String scorePresetCount(int shown, int total) =>
      getString('score_preset_count')
          .replaceAll('{shown}', '$shown')
          .replaceAll('{total}', '$total');
  String get scorePresetNone => getString('score_preset_none');
  String get scorePresetIcon => getString('score_preset_icon');
  String get scorePresetIconTitle => getString('score_preset_icon_title');

  String get scoreBaseScoringTitle => getString('score_base_scoring_title');
  String get scoreEndMatchTitle => getString('score_end_match_title');
  String scoreEndMatchBody(String name) =>
      getString('score_end_match_body').replaceAll('{name}', name);
  String get scoreEndMatchBodyNone => getString('score_end_match_body_none');
  String get scoreEndMatchRegister => getString('score_end_match_register');
  String get scoreEndMatchRemove => getString('score_end_match_remove');
  String get expansionOwned => getString('expansion_owned');
  String get expansionAddToWishlist => getString('expansion_add_to_wishlist');
  String get expansionOnWishlist => getString('expansion_on_wishlist');
  String get expansionAddedToWishlist =>
      getString('expansion_added_to_wishlist');

  String get scoreMaxPoints => getString('score_max_points');
  String get scoreCardEntryModeTitle =>
      getString('score_card_entry_mode_title');
  String get scoreCardEntryCardsOnly =>
      getString('score_card_entry_cards_only');
  String get scoreCardEntryCardsInput =>
      getString('score_card_entry_cards_input');
  String get scoreCardEntryInputOnly =>
      getString('score_card_entry_input_only');
  String get scoreCardsTokensTitle => getString('score_cards_tokens_title');
  String get scoreCardsClear => getString('score_cards_clear');
  String get scoreCardsRemoveLast => getString('score_cards_remove_last');
  String get scoreSelectItemsHint => getString('score_select_items_hint');
  String get scoreItemIncrement => getString('score_item_increment');
  String get scoreItemDecrement => getString('score_item_decrement');

  String get avatarStylePerson => getString('avatar_style_person');
  String get avatarStylePersonDesc => getString('avatar_style_person_desc');
  String get avatarStyleAnime => getString('avatar_style_anime');
  String get avatarStyleAnimeDesc => getString('avatar_style_anime_desc');
  String get avatarStyleRobohash => getString('avatar_style_robohash');
  String get avatarStyleRobohashDesc => getString('avatar_style_robohash_desc');

  String getLanguageDisplayName(String code) {
    switch (code) {
      case 'en':
        return englishUs;
      case 'pt':
        return portuguese;
      case 'es':
        return spanish;
      default:
        return englishUs;
    }
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return AppLocalizations.supportedLanguageCodes.contains(
      locale.languageCode,
    );
  }

  @override
  Future<AppLocalizations> load(Locale locale) {
    // P2-10: translations are in-memory constants, so load
    // synchronously — an async delegate delays the first frame
    // (blank splash) and forces every widget test to settle before
    // anything renders.
    return SynchronousFuture(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
