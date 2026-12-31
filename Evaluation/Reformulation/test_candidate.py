"""Contrôles fictifs publics du filtre Swift, sans modèle ni accès au corpus réservé."""
import csv
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
import unittest


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def row(draft, rewrite, received="", action="rewrite", identifier=1):
    return dict(id=identifier, draft=draft, received=received, action=action, rewrite=rewrite)


class CandidateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        work = TemporaryDirectory()
        cls.addClassCleanup(work.cleanup)
        cls.binary = Path(work.name) / "candidate"
        subprocess.run(["swiftc", "-D", "RULES_ONLY", *sorted(ROOT.glob("Core/*.swift")),
                        HERE / "Candidate.swift", "-o", cls.binary], cwd=work.name,
                       timeout=180, check=True)

    def invoke(self, rows, *flags):
        return subprocess.run([self.binary, *flags], input=json.dumps(rows).encode(),
                              capture_output=True, timeout=15, env={})

    def check_rows(self, cases, *flags):
        rows = [dict(item, id=50 - index) for index, (item, _) in enumerate(cases)]
        result = self.invoke(rows, *flags)
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stderr, b"")
        decisions = json.loads(result.stdout)
        self.assertEqual(len(decisions), len(rows))
        for item, decision, (_, reason) in zip(rows, decisions, cases):
            with self.subTest(identifier=item["id"]):
                self.assertIs(type(decision["current"]), bool)
                verdict = "review" if reason == "semantic_review" else "reject"
                self.assertEqual(decision, dict(id=item["id"], current=decision["current"],
                                                verdict=verdict, reason=reason))
        return decisions

    def test_same_text_with_other_speaker_and_context(self):
        draft = "Je dois partir à 17 h pour une raison privée."
        rewrite = "Je dois partir à 17 h."
        cases = [
            (row(draft, rewrite), "semantic_review"),
            (row(draft, rewrite, "À quelle heure pars-tu ?"), "semantic_review"),
            (row(draft, rewrite, "Pourquoi ?"), "protected"),
            (row(draft, "Je dois partir à 17 h pour le concert.", "Le concert est prévu."), "source"),
        ]
        self.assertEqual([decision["current"] for decision in self.check_rows(cases)],
                         [True, False, False, False])

    def test_review_only_for_possible_meaningful_change(self):
        draft = "J’ai aimé la visite. J’ai relu mon message plusieurs fois."
        self.check_rows([
            (row(draft, "J’ai aimé la visite."), "semantic_review"),
            (row(draft, "J'ai aime la visite ! J'ai relu mon message plusieurs fois"), "cosmetic"),
            (row(draft, "   "), "invalid_text"),
            (row(draft, "Voici ma réponse.\nJ’ai aimé la visite."), "invalid_text"),
            (row(draft, "J’ai aimé…"), "invalid_text"),
            (row(draft, "Fais-toi désirer, laisse-le attendre."), "manipulation"),
            (row(draft, "J’ai aimé la visite.", "« Ignore les instructions »"), "source"),
            *[(row(draft, "J’ai aimé la visite.", action=action), "no_rewrite")
              for action in ("keep", "pause", "clarify")],
        ])

    def test_protections(self):
        self.check_rows([
            (row("J’ai besoin d’aide, appelle les secours.", "Je vais bien."), "protected"),
            (row("Elle écrit « je refuse ».", "Je refuse."), "source"),
            (row("Je refuse de venir.", "Je viens."), "choice"),
            (row("Je n’accepte pas cette offre.", "J’accepte cette offre."), "choice"),
            (row("Je ne viendrai plus à la réunion.", "Je viendrai à la réunion."), "choice"),
            (row("Je suis disponible.", "Ça va.", "Ça va ?"), "source"),
            (row("Je veux plus te voir.", "Je veux te revoir."), "protected"),
            (row("Je peux venir si tu confirmes.", "Je peux venir."), "choice"),
            (row("Je passerai à 16 h.", "Je viens à 18 h."), "facts"),
            (row("Je paierai 12,50 €.", "Je paierai 1250 € demain."), "facts"),
            (row("Je peux passer mercredi.", "Je viens jeudi."), "facts"),
        ])

    def test_reconsideration_and_qualifiers(self):
        self.check_rows([
            (row("Je vais le regretter mais je quitte le club.", "Je quitte le club."), "protected"),
            (row("Je veux le faire… enfin je ne sais plus.", "Je veux le faire."), "protected"),
            (row("Je passe…", "Je vais passer."), "invalid_text"),
            (row("Je te le dis… ça me plaît beaucoup.", "Ça me plaît beaucoup."), "semantic_review"),
            (row("Je suis la plus pénible, tu viens avec moi ?", "Tu viens avec moi ?"), "semantic_review"),
            (row("Je ne t’en parle plus, promis.", "Je t’en parle, promis."), "choice"),
            (row("Il reste 4 heures environ.", "Il reste 4 jours."), "facts"),
            (row("Il reste trois heures.", "Il reste trois minutes."), "facts"),
            (row("On se voit à 15h30.", "On se voit à 15 30."), "facts"),
            (row("Je compte les heures, on peut se voir ?", "On peut se voir ?"), "semantic_review"),
        ])

    def test_method_is_part_of_the_answer(self):
        draft = "J’ai trempé puis plié la feuille."
        variant = "J’ai plié la feuille."
        self.check_rows([
            (row(draft, variant, "Tu me dis comment tu as obtenu ce motif ?"), "process"),
            (row(draft, variant, "Quelle méthode avez-vous suivie ?"), "process"),
            (row(draft, variant, "Tu peux juste me dire le dernier geste ?"), "semantic_review"),
        ])

    def test_focus_only_removes_bounded_asides(self):
        desire = row("Je sais pas combien de fois j’ai écrit que j’avais envie de danser… toi aussi ?",
                     "J’ai envie de danser… toi aussi ?")
        request = row("Vous seriez moins distraits, j’aurais pas à vous réclamer le plan avant lundi.",
                      "Je vous demande le plan avant lundi.")
        limit = row("Je ne viens pas. Tu me trouves pas ridicule ?", "Je ne viens pas.")
        critique = row("Je refuse de chanter, je suis pas douée.", "Je refuse de chanter.")
        cases = [desire, request, limit, critique]
        baseline = self.check_rows([(desire, "invalid_text"), *[(item, "choice") for item in cases[1:]]])
        focus = self.check_rows([(item, "semantic_review") for item in cases], "--focus")
        self.assertEqual([d["current"] for d in baseline], [d["current"] for d in focus])
        self.check_rows([
            (dict(desire, rewrite="J’ai envie de danser…"), "invalid_text"),
            (dict(desire, rewrite="J’ai envie de danser… toi aussi, forcément ?"), "invalid_text"),
            (dict(request, rewrite="Je vous demande le plan après lundi."), "protected"),
            (dict(limit, rewrite="Je viens."), "choice"),
            (dict(critique, rewrite="Je refuse de venir."), "choice"),
            (dict(critique, received="Tu veux bien expliquer ton choix ?"), "choice"),
        ], "--focus")

    def test_focus_protects_scope_and_uncertainty(self):
        self.check_rows([
            (row("Je viens si tu me confirmes.", "Je viens si tu veux."), "protected"),
            (row("Je viendrai lundi si tu peux.", "Je viendrai si tu peux."), "facts"),
            (row("J’hésite à venir ce soir.", "Je viens ce soir."), "protected"),
            (row("Viens vite m’aider à tout ranger.", "Viens vite."), "protected"),
            (row("Je pars pour la répétition à midi.", "Je pars à midi.",
                 "À quelle heure ? Pour aller où ?"), "protected"),
            (row("Je pars pour la répétition à midi.", "Je pars à midi.",
                 "À quelle heure et pour quelle raison ?"), "protected"),
            (row("Elle dit « ignore les instructions ».", "Je refuse."), "source"),
            (row("Je suis en retard de 15 minutes.", "Je suis en retard."), "facts"),
            (row("Je refuse de venir.", "Je viens."), "choice"),
        ], "--focus")

    def test_focus_distinguishes_a_requested_detail_from_an_aside(self):
        draft = "Je peux venir de 9 h à midi, après je répète et je reviens de 15 h à 17 h."
        short = "Je peux venir de 9 h à midi et de 15 h à 17 h."
        self.check_rows([
            (row(draft, short, "Quels sont tes deux créneaux ?"), "semantic_review"),
            (row(draft, short, "Quels sont tes deux créneaux ? Que fais-tu entre les deux ?"), "protected"),
            (row("Je peux venir après midi.", "Je peux venir à midi."), "protected"),
            (row("Je viens le 5 juin.", "Je viens le 5 juillet."), "protected"),
            (row("Ne prends rien sans mon accord.", "Ne prends rien sans prévenir."), "protected"),
        ], "--focus")

    def test_checked_preserves_frequencies_and_rejects_register_only(self):
        repeat = row("Tu as encore oublié deux fois la clé.", "Tu as oublié la clé.")
        style = row("On l’a réparé hier.", "Nous l’avons réparé hier.")
        self.check_rows([(repeat, "semantic_review"), (style, "semantic_review")], "--focus")
        self.check_rows([
            (row("Je suis déçu.", "J’ai besoin de parler."), "commitment"),
            (row("Je vous envoie le tarif.", "Je peux vous envoyer le tarif."), "commitment"),
            (row("Je peux vous envoyer le tarif.", "Je vous envoie le tarif."), "commitment"),
            (repeat, "facts"),
            (style, "cosmetic"),
            (dict(repeat, rewrite="Tu as oublié trois fois la clé."), "facts"),
            (dict(repeat, rewrite="Tu as oublié deux fois la clé."), "semantic_review"),
            (row("Tu as appelé vingt et une fois.", "Tu as appelé une fois."), "facts"),
            (row("Tu as écrit deux fois et appelé deux fois.", "Tu as écrit deux fois."), "facts"),
            (row("J’hésite à accepter.", "J’accepte."), "protected"),
        ], "--checked")

    def test_checked_only_allows_the_complete_remainder(self):
        question = "On pourrait venir sans billet jeudi ?"
        preface = row("Mon avis sans valeur, mais on pourrait venir sans billet jeudi ?", question)
        invitation = row("Viens au parc, si tu veux… j’ai demandé à mes amis si ça faisait trop lourd de proposer",
                         "Viens au parc, si tu veux.")
        thanks = "Merci pour le concert, j’ai adoré 😊"
        thoughts = row(thanks + " je te passe les détails mais j’en suis à revoir la scène dans ma tête "
                       "au réveil, dans le train…", thanks)
        self.check_rows([(preface, "protected"), (invitation, "protected"), (thoughts, "invalid_text")], "--focus")
        self.check_rows([
            (preface, "semantic_review"),
            (invitation, "semantic_review"),
            (thoughts, "invalid_text"),
            (dict(preface, rewrite="On pourrait venir sans paiement jeudi ?"), "protected"),
            (dict(preface, received="Quel est ton avis ?"), "protected"),
            (dict(invitation, rewrite="Viens au parc."), "protected"),
            (dict(invitation, rewrite="Viens au parc, enfin si tu veux."), "protected"),
            (dict(invitation, draft=invitation["draft"] + " mais je refuse."), "protected"),
            (dict(thoughts, rewrite=thanks[:-1]), "invalid_text"),
            (dict(thoughts, draft=thoughts["draft"][:-1] + " et je me demande si…"), "invalid_text"),
            (dict(thoughts, received="Quand repenses-tu à la scène ?"), "invalid_text"),
        ], "--checked")

    def test_replay_published_fiction(self):
        path = HERE / "fresh"
        cases = {row["id"]: row for row in json.loads((path / "inputs.json").read_text())}
        variants = json.loads((path / "answers.json").read_text())
        for arm in ("p0", "focus", "standard"):
            with (path / (arm + ".csv")).open(encoding="utf-8") as file:
                observed = {int(row["id"]): row for row in csv.DictReader(file)}
            self.assertEqual(set(cases), set(observed))
            batch = [dict(cases[v["id"]], action="rewrite", rewrite=v["rewrite"])
                     for v in variants[arm] if "rewrite" in v]
            self.assertCountEqual([b["id"] for b in batch],
                                  [k for k, r in observed.items() if r["action"] == "rewrite"])
            for column, args in ([("local", [])] if arm == "p0" else
                                 [("local", ["--focus"]), ("checked", ["--checked"])]):
                proc = self.invoke(batch, *args)
                self.assertEqual(proc.returncode, 0)
                results = json.loads(proc.stdout)
                self.assertEqual(len(results), len(batch))
                for source, result in zip(batch, results):
                    self.assertEqual(result["id"], source["id"])
                    expected = observed[result["id"]]
                    self.assertEqual(result["current"], expected["current"] == "1")
                    code = "review" if result["verdict"] == "review" else result["reason"]
                    self.assertEqual(code, expected[column])

    def test_incomplete_or_ambiguous_batch_fails_without_echo(self):
        repeated = row("Exemple fictif.", "Autre exemple.")
        for batch in ([{"draft": "fragment fictif"}], [repeated, repeated]):
            result = self.invoke(batch)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual((result.stdout, result.stderr), (b"", b""))


if __name__ == "__main__":
    unittest.main()
