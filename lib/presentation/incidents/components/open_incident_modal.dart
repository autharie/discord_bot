import 'package:discord_bot/application/autharie_contract.dart';
import 'package:discord_bot/application/incidents/incident_card.dart';
import 'package:discord_bot/domain/actor.dart';
import 'package:discord_bot/domain/incident.dart';
import 'package:discord_bot/domain/subject.dart';
import 'package:discord_bot/presentation/actions/components/action_form.dart';
import 'package:discord_bot/presentation/shared/private_answer.dart';
import 'package:mineral/api.dart';
import 'package:mineral/container.dart';
import 'package:mineral/events.dart';

const _longestTitle = 100;
const _longestDescription = 2000;

ModalBuilder openIncidentModal(Subject? subject) =>
    ModalBuilder(subject == null ? 'open' : 'open:$subject')
      ..setTitle('Ouvrir un incident')
      ..addTextInput(
        customId: 'title',
        label: 'Titre',
        maxLength: _longestTitle,
        isRequired: true,
      )
      ..addSelectMenu(
        label: 'Sévérité',
        isRequired: true,
        menu: SelectMenu.text('severity', [
          SelectMenuOption(
            label: 'SEV1',
            description: 'Clients impactés ou données en danger',
            value: Severity.sev1.name,
          ),
          SelectMenuOption(
            label: 'SEV2',
            description: 'Service dégradé, sans perte',
            value: Severity.sev2.name,
          ),
          SelectMenuOption(
            label: 'SEV3',
            description: 'Gêne mineure, peut attendre',
            value: Severity.sev3.name,
          ),
        ]),
      )
      ..addTextInput(
        customId: 'description',
        label: 'Description',
        style: TextInputStyle.paragraph,
        maxLength: _longestDescription,
        isRequired: false,
      );

final class OpenIncidentModal
    extends GuildModalSubmitEvent<Map<String, dynamic>> {
  @override
  Future<void> handle(GuildModalContext ctx, Map<String, dynamic> data) async {
    final Subject? subject;
    switch (ctx.customId.split(':')) {
      case ['open']:
        subject = null;
      case ['open', final kind, final id]:
        subject = Subject(kind: kind, id: id);
      default:
        return;
    }

    await answerPrivately(ctx.interaction, () async {
      final incident = await ioc.resolve<AutharieContract>().openIncident(
        Actor(ctx.member.id.value),
        NewIncident(
          title: fieldValue(data['title'])!,
          severity: Severity.values.byName(fieldValue(data['severity'])!),
          description: fieldValue(data['description']),
          subject: subject,
        ),
      );
      return MessageBuilder.text('Incident ouvert : ${titleOf(incident)}');
    });
  }
}
