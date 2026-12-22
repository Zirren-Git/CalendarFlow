/// Every string the Planner widgets draw, as one value.
///
/// The Planner library holds no translation of its own, because a widget that
/// carries its own text cannot be reused in a language the app adds later. A
/// screen builds this value from its own localisation and passes it down, and a
/// widget that is given nothing still draws its English default.
class PlannerLabels {
  const PlannerLabels({
    this.customizeHub = 'Customize hub',
    this.add = 'Add',
    this.expand = 'Expand',
    this.collapse = 'Collapse',
    this.resize = 'Resize',
    this.resizeWide = 'Take the whole row',
    this.keep = 'Keep',
    this.hidden = 'Hidden',
    this.moveUp = 'Move up',
    this.moveDown = 'Move down',
    this.reset = 'Reset',
    this.save = 'Save',
    this.synced = 'Synced',
    this.emptyTasks = 'No tasks today',
    this.emptyTimeline = 'Nothing scheduled',
    this.emptyUpcoming = 'Nothing coming up',
    this.notesHint = 'Write a note',
    this.sectionNotes = 'Notes',
    this.noNotes = 'No notes',
    this.sectionSubtasks = 'Subtasks',
    this.noSubtasks = 'No subtasks',
    this.sectionRecurrence = 'Recurrence',
    this.noRecurrence = 'Does not repeat',
    this.sectionSource = 'CalDAV source',
    this.noSource = 'This device only',
    this.sectionPeople = 'People',
    this.noPeople = 'No people linked',
    this.sectionPlaces = 'Places',
    this.noPlaces = 'No places linked',
    this.close = 'Close',
    this.task = 'Task',
    this.event = 'Event',
    this.note = 'Note',
    this.titleHint = 'What do you need to do?',
    this.date = 'Date',
    this.group = 'Group',
    this.place = 'Place',
    this.person = 'Person',
    this.notes = 'Notes',
    this.cancel = 'Cancel',
  });

  /// The button that opens the hub customization dialog.
  final String customizeHub;

  /// The quick-action button a module card can show.
  final String add;

  /// The tooltips of a collapsible module card.
  final String expand;
  final String collapse;

  /// The tooltips of the resize control on a module card.
  final String resize;
  final String resizeWide;

  /// The button that keeps a note the user typed on the hub.
  final String keep;

  /// The customization dialog.
  final String hidden;
  final String moveUp;
  final String moveDown;
  final String reset;
  final String save;

  /// The prefix of the line that says when a source was last synchronized.
  final String synced;

  /// The line a module shows when it has nothing.
  final String emptyTasks;
  final String emptyTimeline;
  final String emptyUpcoming;

  /// The inline note field of the notes module.
  final String notesHint;

  /// The inspector panel.
  final String sectionNotes;
  final String noNotes;
  final String sectionSubtasks;
  final String noSubtasks;
  final String sectionRecurrence;
  final String noRecurrence;
  final String sectionSource;
  final String noSource;
  final String sectionPeople;
  final String noPeople;
  final String sectionPlaces;
  final String noPlaces;
  final String close;

  /// The quick-add sheet.
  final String task;
  final String event;
  final String note;
  final String titleHint;
  final String date;
  final String group;
  final String place;
  final String person;
  final String notes;
  final String cancel;

  /// The labels the app supplies when it builds this value.
  ///
  /// A caller that only localizes part of the set can start here, so a new
  /// label is added to the app without touching this constant.
  static const PlannerLabels english = PlannerLabels();
}




