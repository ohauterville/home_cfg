---
name: contribute-to-public-repo
description: Contribuer proprement à un dépôt GitHub public à partir d'un fork (branche, tests, linters, commit signé, rebase, amend, push --force-with-lease, pull request, revue, rétroportage, nettoyage), avec le détail de chaque commande git et le cas où l'utiliser. À utiliser pour proposer un correctif à un projet dont on n'est pas mainteneur, ou quand un push, un rebase, un DCO ou un linter pose problème.
---

# Contribuer à un dépôt public (fork → PR → rétroportage)

Variables utilisées dans cette note (à **remplacer** par les vraies valeurs, sans les chevrons) :

| Variable | Exemple |
|---|---|
| `<user>` | ton compte GitHub |
| `<owner>/<repo>` | `open-navigation/opennav_coverage` |
| `<base>` | branche visée par la PR (`main`, `jazzy-v2`, `ros2`, …) |
| `<topic>` | ta branche de travail (`fix/swath_end`) |

Attention : dans un terminal bash, écrire `<base>` tel quel est lu comme une redirection de fichier
et donne « erreur de syntaxe près du symbole newline ». Toujours taper la vraie valeur.

Principes qui évitent 90 % des problèmes :

- **Une PR = un sujet.** Rien de sans rapport avec le correctif (pas de debug, pas de config locale).
- **Jamais de travail sur `<base>`** : toujours sur une branche dédiée.
- **Le test d'abord** : un test qui échoue avant le correctif et passe après.
- **`origin` = ton fork, `upstream` = le dépôt d'origine.** On pousse sur `origin`, on lit `upstream`.
- **Relire avant de pousser** : `git diff --staged`, `git log`, et ne jamais laisser de code de debug.

---

## 1. Mise en place (une seule fois)

### 1.1 Fork et clone

1. Sur GitHub : bouton **Fork** du dépôt `<owner>/<repo>`.
2. Clone **ton fork** en SSH, puis ajoute le dépôt d'origine :

```bash
git clone git@github.com:<user>/<repo>.git
cd <repo>
git remote add upstream https://github.com/<owner>/<repo>.git
git fetch upstream
git remote -v        # origin = ton fork (SSH), upstream = dépôt d'origine
```

`upstream` peut rester en HTTPS : le dépôt est public et on ne pousse jamais dessus.

### 1.2 Authentification (SSH)

GitHub refuse les mots de passe de compte en HTTPS (« Password authentication is not supported »).
Utilise SSH.

```bash
ssh -T git@github.com            # attendu : "Hi <user>! You've successfully authenticated"
git remote set-url origin git@github.com:<user>/<repo>.git   # si origin était en https://
```

Plusieurs comptes (pro / perso) : une config par dossier.

```ini
# ~/.gitconfig
[includeIf "gitdir:~/github_perso/"]      # le "/" final est obligatoire
    path = ~/github_perso/.gitconfig

# ~/github_perso/.gitconfig
[user]
    name = Ton Nom
    email = ton.email@exemple.org
[core]
    sshCommand = ssh -i ~/.ssh/id_perso -o IdentitiesOnly=yes
```

Vérifier que la config s'applique au dépôt :

```bash
git config --show-origin -l | grep -i -E "sshcommand|user\.(name|email)"
ssh -vT git@github.com 2>&1 | grep -i -E "identity file|offering|permission"
```

`Permission denied (publickey)` : la clé proposée n'est pas enregistrée sur le bon compte
(GitHub → Settings → SSH and GPG keys) ou le `includeIf` ne couvre pas le dossier.

### 1.3 Lire les règles du projet

Avant de coder : `CONTRIBUTING.md`, le modèle de PR (`.github/pull_request_template.md`), les
workflows de CI (`.github/workflows/`), les issues ouvertes (le bug est peut-être déjà signalé), et les
PR récemment fusionnées (branche cible, style des messages).

À relever : signature **DCO** exigée (`git commit -s`), linters, `pre-commit`, convention de messages.

Exemple pour `opennav_coverage` : pas de `pre-commit`, mais un workflow `lint.yml` qui lance les
linters `ament_*` (copyright, xmllint, cpplint, uncrustify, pep257, flake8) et un contrôle DCO.

---

## 2. Avant chaque contribution

### 2.1 Mettre le fork à jour

```bash
git fetch upstream
git switch <base>
git merge --ff-only upstream/<base>      # échoue s'il y a des commits locaux sur <base> : c'est un signal
git push origin <base>
# alternative GitHub CLI : gh repo sync <user>/<repo> --branch <base>
```

### 2.2 Créer la branche de travail depuis l'amont

```bash
git switch -c <topic> --no-track upstream/<base>
```

`--no-track` évite que la branche suive `upstream/<base>` par défaut (source de pushs confus).

---

## 3. Développer, tester, passer les linters

1. Écris **le test d'abord** et vérifie qu'il échoue sans le correctif.
2. Corrige, relance : il doit passer, ainsi que tous les tests existants.
3. Reste minimal : pas de reformatage de fichiers entiers, pas de renommages.
4. **Retire tout code de debug** (`std::cerr`, `RCLCPP_INFO` temporaires) avant de committer.

### Projets ROS 2 / colcon

```bash
colcon build --packages-select <package>
colcon test --packages-select <package> --event-handlers console_direct+
colcon test-result --verbose
```

### Linters `ament_*` (les mêmes que la CI)

Un autre formateur (clang-format, celui de l'éditeur) ne produit pas exactement le même résultat :
il faut passer **les outils du projet** sur **tes fichiers uniquement**.

```bash
source /opt/ros/<distro>/setup.bash
FILES=$(git diff --name-only upstream/<base>...HEAD | grep -E '\.(cpp|hpp|h)$')
echo "$FILES"

ament_uncrustify --reformat $FILES      # reformate (style ROS)
ament_uncrustify $FILES                 # vérifie : doit passer
ament_cpplint $FILES                    # règles Google : 100 colonnes, includes… (corriger à la main)
ament_copyright $FILES                  # en-tête de licence
```

Puis **relire le diff** : seules tes lignes doivent avoir changé.

```bash
git diff --stat
git diff
git restore -p <fichier>                # annuler au cas par cas les morceaux reformatés sans rapport
```

Désactiver le « format on save » de l'éditeur pour ce dépôt seulement (en VS Code :
`"editor.formatOnSave": false` dans `.vscode/settings.json` du dépôt forké).

Garde-fou optionnel : un crochet local `.git/hooks/pre-commit` (rendre exécutable avec `chmod +x`)
qui bloque le commit si les linters échouent. ROS 2 doit être sourcé dans le terminal.

```sh
#!/bin/sh
files=$(git diff --cached --name-only --diff-filter=ACM | grep -E '\.(cpp|hpp|h)$')
[ -z "$files" ] && exit 0
ament_uncrustify $files && ament_cpplint $files
```

---

## 4. Committer (et signer)

```bash
git status
git add <fichiers précis>          # éviter "git add ." qui embarque des fichiers parasites
git diff --staged                  # relire ce qui part
git commit -s                      # -s : signature DCO (voir §10)
```

Message de commit :

- 1re ligne : impératif, ≤ 72 caractères (`Fix swath end points in coverage path message`).
- Corps : **pourquoi** (la cause), puis ce qui change. `Fixes #123` si une issue existe.

Vérifier la signature :

```bash
git log -1 --format='%an <%ae>%n%b'      # doit afficher: Signed-off-by: ton nom <ton email>
```

Vérifier ce que contiendra la PR :

```bash
git log --oneline upstream/<base>..HEAD        # seulement TES commits
git diff --stat upstream/<base>...HEAD         # seulement TES fichiers (3 points = depuis l'ancêtre commun)
```

---

## 5. Réécrire l'historique : amend, rebase, reset

Règle générale : **tant que la branche n'est pas poussée, tout est libre. Une fois poussée, toute
réécriture (amend, rebase, reset) change les hash et impose `git push --force-with-lease`** (§10).

### 5.1 Corriger le dernier commit (oubli de `-s`, formatage, petite retouche)

```bash
git status                                 # rien d'indexé par accident
git commit --amend -s --no-edit            # ajoute juste la signature, fichiers et message inchangés
# ou, pour inclure une correction de fichier :
git add <fichier> && git commit --amend --no-edit     # (ajouter -s si besoin)
git push --force-with-lease origin <topic>            # nécessaire si déjà poussé
```

### 5.2 Signer plusieurs commits d'un coup

```bash
git rebase --signoff upstream/<base>
git log --format='%h %s%n%b' upstream/<base>..HEAD    # chaque commit doit avoir son Signed-off-by
git push --force-with-lease origin <topic>
```

### 5.3 L'amont a avancé : rebase

```bash
git fetch upstream
git rebase upstream/<base>
```

En cas de conflit :

```bash
git status                       # fichiers en conflit
# éditer les fichiers (supprimer <<<<<<<, =======, >>>>>>>), puis :
git add <fichiers résolus>
git rebase --continue
# abandonner et revenir à l'état d'avant : git rebase --abort
```

Puis, si la branche était déjà poussée : `git push --force-with-lease origin <topic>`.

### 5.4 Corriger un commit plus ancien que le dernier

```bash
git add <fichier corrigé>
git commit --fixup <hash_du_commit_visé>
git rebase -i --autosquash upstream/<base>      # l'éditeur s'ouvre déjà ordonné : enregistrer et fermer
git push --force-with-lease origin <topic>
```

### 5.5 Tout regrouper en un seul commit propre

```bash
git add <fichiers>
git reset --soft $(git merge-base HEAD upstream/<base>)   # retire les commits, GARDE les modifications
git commit -s -m "Titre court" -m "Cause et correctif en quelques lignes"
git rebase upstream/<base>
git push --force-with-lease origin <topic>
```

Ne pas faire `git reset --soft upstream/<base>` directement : si l'amont a avancé, le commit
annulerait les changements récents de l'amont. `merge-base` donne le vrai point de départ.

### 5.6 Branche « polluée » (commits sans rapport) : repartir proprement

```bash
git log --oneline upstream/<base>..<topic>                 # repérer les hash utiles
git switch -c <topic>-clean --no-track upstream/<base>
git cherry-pick <hash1> [<hash2> …]                        # dans l'ordre
```

---

## 6. Pousser et ouvrir la PR

```bash
git push -u origin <topic>
```

### Par le navigateur

Après le push, GitHub affiche **Compare & pull request**. Vérifier :

- base repository : `<owner>/<repo>` ; **base** : `<base>` ;
- head repository : ton fork ; **compare** : `<topic>`.

### Avec la CLI GitHub

```bash
gh pr create --repo <owner>/<repo> --base <base> --head <user>:<topic> \
  --title "Titre court à l'impératif" --body-file pr_body.md          # ajouter --draft pour un brouillon
gh pr status
gh pr checks
```

### Modèle de description (en anglais pour un projet international)

```markdown
## Summary
What is wrong, in one or two sentences.

## Cause
Why it happens (the actual root cause).

## Fix
What this PR changes.

## Test
Which test was added; it fails before the fix and passes after.

## Reproduction (before the fix)
Minimal commands and the observed output.

## Limitations
What is not covered (be explicit).
```

Les remarques sans rapport (autre bug repéré) vont dans une **issue séparée**.

---

## 7. Pendant la revue

Un commentaire de relecteur demande une retouche (exemple : « utilise `atEnd()` plutôt que ta formule ») :

```bash
# 1. modifier le code, puis refaire les contrôles
ament_uncrustify --reformat <fichier>; ament_cpplint <fichier>
colcon build --packages-select <package>
colcon test --packages-select <package> --event-handlers console_direct+

# 2a. garder un seul commit (le plus courant)
git add <fichier>
git commit -s --amend --no-edit
git push --force-with-lease origin <topic>

# 2b. ou montrer la retouche dans un commit séparé (pas de force push)
git commit -s -m "Use PathState::atEnd() and document the BACKWARD case"
git push origin <topic>
```

Puis répondre dans la discussion de la PR (court, factuel, en citant ce qui a changé).
La PR se met à jour seule : ne jamais en ouvrir une nouvelle pour une retouche.

Autres cas :

- **La CI échoue** : ouvrir l'onglet Checks, lire le log (fichier et ligne), corriger en local, relancer, pousser.
- **Le DCO échoue** : un commit n'a pas de `Signed-off-by` → §5.1 ou §5.2.
- **On demande de rebaser ou de « squasher »** : §5.3 et §5.5.
- **Autre branche cible demandée** : changer la *base* de la PR dans l'interface (ou rebaser sur la nouvelle base puis `--force-with-lease`).
- **Un test que tu viens d'écrire échoue** : lire la valeur attendue et la valeur obtenue. Une valeur qui
  correspond à un *autre* élément (ex. la fin du dernier swath au lieu du premier) indique souvent un
  mauvais indice (`path.back()` au lieu de `path[i - 1]`).

---

## 8. Rétroportage (backport) vers d'autres branches

Quand les mainteneurs demandent le même correctif sur d'autres branches (distributions ROS, branches de
version) : **une PR par branche cible**, avec le même commit.

### 8.1 Vérifier les branches cibles

```bash
git fetch upstream
git branch -r | grep upstream                    # noms exacts : upstream/ros2, upstream/lyrical, …
git show upstream/<cible>:<chemin/du/fichier> | grep -n "<fonction ou mot-clé>"
```

Regarder si le code visé existe et s'il est identique : une autre version de dépendance (ex. une
autre version de Fields2Cover) peut obliger à adapter le correctif.

### 8.2 Un `cherry-pick` par cible

```bash
git switch -c <topic>-<cible> --no-track upstream/<cible>
git cherry-pick -x -s <hash_de_ton_commit>
```

- Le hash de ton commit : `git log --oneline -1 <topic>`.
- Si la PR d'origine a été fusionnée en « squash », le hash sur la branche d'origine est différent :
  `git log upstream/<base> --oneline --grep="mot du titre"`. Le contenu est le même, les deux marchent.

En cas de conflit :

```bash
git status
# corriger les fichiers, puis
git add <fichiers>
git cherry-pick --continue
# renoncer : git cherry-pick --abort
```

### 8.3 Tester (avec honnêteté)

```bash
git log --oneline upstream/<cible>..HEAD         # seulement le commit rétroporté
colcon build --packages-select <package>
colcon test --packages-select <package> --event-handlers console_direct+
```

Si tu n'as pas la distribution correspondante installée, la compilation locale peut échouer pour des
raisons d'API sans rapport avec ton correctif. Laisse alors la CI de la PR trancher, et **dis-le dans la
description** plutôt que d'affirmer que ça marche.

### 8.4 Pousser et ouvrir chaque PR

```bash
git push -u origin <topic>-<cible>
gh pr create --repo <owner>/<repo> --base <cible> --head <user>:<topic>-<cible> \
  --title "<titre d'origine> (backport to <cible>)" \
  --body "Backport of #<numéro de la PR d'origine>, requested by @<mainteneur>. <Adaptations éventuelles>."
```

Puis poster les liens des PR de rétroportage dans la discussion de la PR d'origine.

---

## 9. Après la fusion

```bash
git switch <base>
git fetch upstream
git merge --ff-only upstream/<base>
git push origin <base>
git branch -d <topic>
git push origin --delete <topic>
```

---

## 10. Dictionnaire des commandes : ce que ça fait, quand l'utiliser

### `git fetch` / `git pull`

- **Fait** : `fetch` télécharge les nouveautés d'un remote **sans modifier** tes branches ni tes fichiers. `pull` = `fetch` + fusion automatique.
- **Utiliser** : `git fetch upstream` avant de comparer ou de rebaser. Éviter `pull` sur une branche de travail (il crée des commits de fusion inutiles).

### `git merge --ff-only upstream/<base>`

- **Fait** : avance ta branche locale jusqu'à celle de l'amont, **seulement si** c'est une simple avance (« fast-forward »). Sinon il refuse.
- **Utiliser** : synchroniser `<base>` de ton fork. Un refus signale que `<base>` contient des commits locaux qui ne devraient pas y être.

### `git switch -c <nom> --no-track <point_de_départ>`

- **Fait** : crée une branche à partir d'un point (ici `upstream/<base>`) et bascule dessus. `--no-track` évite de lier la branche à l'amont.
- **Utiliser** : début de chaque contribution ; aussi pour une branche de rétroportage.

### `git commit -s` (signoff, DCO)

- **Fait** : ajoute à la fin du message la ligne `Signed-off-by: Nom <email>`. C'est l'attestation DCO (« Developer Certificate of Origin ») exigée par beaucoup de projets. **Ce n'est pas la signature cryptographique** (GPG/SSH, option `-S`).
- **Utiliser** : sur chaque commit d'une PR quand le projet exige le DCO (la CI affiche un échec « DCO »).
- **Attention** : nom et email du `Signed-off-by` doivent correspondre à ceux de l'auteur du commit (`git config user.name` / `user.email`).

### `git commit --amend`

- **Fait** : remplace le **dernier** commit par un nouveau (nouveau hash) en y ajoutant ce qui est indexé et/ou en changeant le message.
  - `--no-edit` : garde le message tel quel.
  - `-s` : ajoute la signature.
  - `--reset-author` : remet l'auteur et la date à la config actuelle (utile si le mauvais email a été utilisé).
- **Utiliser** : oubli de `-s`, faute dans le message, petit oubli de fichier, formatage à corriger, retouche de revue sur un PR à un seul commit.
- **Attention** : ne concerne que le dernier commit. Si le commit était déjà poussé, il faut ensuite `git push --force-with-lease`.

### `git push` / `git push -u` / `git push --force-with-lease`

- **`git push -u origin <topic>`** : envoie la branche et mémorise `origin/<topic>` comme suivi ; les `git push` suivants n'ont plus besoin d'arguments. À utiliser pour le premier push.
- **`git push`** : envoi normal ; refusé si le distant a des commits que tu n'as pas (« non-fast-forward »).
- **`git push --force-with-lease origin <topic>`** : écrase la branche distante par la tienne **seulement si** le distant est dans l'état que tu connais. Si quelqu'un d'autre (ou toi depuis une autre machine) y a ajouté un commit, il refuse.
- **Utiliser** `--force-with-lease` après toute réécriture d'une branche **déjà poussée** : `--amend`, `rebase`, `reset`, `--autosquash`.
- **Ne pas utiliser** `--force` (écrase sans garde-fou). Ne **jamais** forcer sur `<base>` ou sur une branche partagée.
- **Limite** : si tu fais un `git fetch` entre-temps, le garde-fou croit que tu as « vu » les nouveautés. Ne l'utilise que sur ta propre branche de PR.

### `git rebase upstream/<base>`

- **Fait** : rejoue tes commits **au-dessus** de la version actuelle de `<base>` (nouveaux hash). Historique linéaire, sans commit de fusion.
- **Utiliser** : l'amont a avancé ; avant d'ouvrir la PR ; quand les mainteneurs demandent de mettre la branche à jour.
- **Options utiles** :
  - `--signoff` : ajoute `Signed-off-by` à tous les commits rejoués.
  - `-i` (interactif) : réordonner, fusionner (`squash`/`fixup`), reformuler (`reword`), supprimer (`drop`).
  - `-i --autosquash` : place automatiquement les commits `--fixup` devant le commit visé.
- **Sortie de secours** : `git rebase --abort` ; reprise après un conflit : `git rebase --continue`.

### `git commit --fixup <hash>`

- **Fait** : crée un commit marqué « correction de `<hash>` », à fusionner plus tard avec `rebase -i --autosquash`.
- **Utiliser** : corriger un commit **ancien** (pas le dernier) sans refaire un rebase à la main.

### `git reset --soft | --mixed | --hard <commit>`

- **Fait** : déplace la branche vers `<commit>`.
  - `--soft` : garde les modifications **indexées** (prêtes à committer). Sert à regrouper des commits.
  - `--mixed` (défaut) : garde les modifications dans les fichiers, **non indexées**.
  - `--hard` : **efface** les modifications. À éviter ; ne l'utiliser que pour réaligner une branche sur l'amont.
- **Utiliser** : `reset --soft $(git merge-base HEAD upstream/<base>)` pour fusionner tous tes commits en un.
- **Filet** : `git reflog` retrouve l'ancien état.

### `git merge-base HEAD upstream/<base>`

- **Fait** : affiche le dernier ancêtre commun (le point d'où ta branche est partie).
- **Utiliser** : dans un `reset --soft`, pour ne pas annuler les changements récents de l'amont.

### `git cherry-pick [-x] [-s] <hash>`

- **Fait** : copie **un commit** précis sur la branche courante.
  - `-x` : ajoute « (cherry picked from commit …) » dans le message (seulement sans conflit).
  - `-s` : ajoute la signature.
- **Utiliser** : rétroportage (§8), ou extraire ton correctif d'une branche polluée (§5.6).
- **Reprise** : `--continue` après un conflit résolu, `--abort` pour renoncer.

### `git restore`

- **`git restore --staged <fichier>`** : retire le fichier de l'index (avant commit) sans toucher à son contenu.
- **`git restore -p <fichier>`** : choisir **morceau par morceau** ceux à annuler (utile pour défaire un reformatage sans rapport).
- **`git restore <fichier>`** : annule les modifications du fichier (**irréversible** si non commité).

### `git diff` et `git log` : `..` ou `...`

- `git log upstream/<base>..HEAD` : les commits présents dans ta branche mais pas dans l'amont (= ta PR).
- `git diff upstream/<base>...HEAD` (3 points) : les changements de ta branche **depuis l'ancêtre commun** (= le contenu de ta PR).
- `git diff upstream/<base>..HEAD` (2 points) : différence brute entre les deux pointes, qui inclut les changements récents de l'amont. À éviter pour juger une PR.
- `git diff --staged` : ce qui est indexé, donc ce qui partira dans le prochain commit.

### `git reflog`

- **Fait** : journal de tous les déplacements de `HEAD`, y compris après un reset, un rebase ou un amend.
- **Utiliser** : retrouver un commit « perdu » (`git reset --hard <hash>` pour y revenir, avec prudence).

### `gh` (GitHub CLI)

- `gh pr create` : ouvre une PR ; `gh pr status` : état de tes PR ; `gh pr checks` : état de la CI ;
  `gh repo sync` : synchronise ton fork. Alternative : tout faire dans le navigateur.

---

## 11. Quelle commande dans quelle situation

| Situation | Commande |
|---|---|
| J'ai oublié `-s` sur le dernier commit | `git commit --amend -s --no-edit` puis `git push --force-with-lease origin <topic>` |
| J'ai oublié `-s` sur plusieurs commits | `git rebase --signoff upstream/<base>` puis `git push --force-with-lease …` |
| Je dois corriger le formatage du dernier commit | reformater, `git add <f>`, `git commit --amend --no-edit` (`-s` si besoin), force-with-lease |
| Je dois corriger un commit plus ancien | `git commit --fixup <hash>` puis `git rebase -i --autosquash upstream/<base>` |
| Je veux un seul commit propre | `git reset --soft $(git merge-base HEAD upstream/<base>)` puis `git commit -s …` |
| L'amont a avancé / conflit de fusion annoncé | `git fetch upstream && git rebase upstream/<base>` puis force-with-lease |
| Mon premier push de la branche | `git push -u origin <topic>` |
| Ma PR contient des commits en trop | `git log upstream/<base>..HEAD`, puis §5.6 (cherry-pick sur branche propre) |
| Je veux annuler mon dernier commit en gardant le travail | `git reset --soft HEAD~1` |
| Un fichier parasite est dans l'index | `git restore --staged <f>` |
| Un reformatage a touché du code qui n'est pas à moi | `git restore -p <f>` |
| Le mainteneur veut le correctif sur d'autres branches | §8 : `git cherry-pick -x -s <hash>` sur chaque branche cible |
| J'ai commité sur `<base>` par erreur | `git branch <topic>` ; `git switch <base>` ; `git reset --hard upstream/<base>` |
| « J'ai tout cassé » | `git reflog` puis `git reset --hard <hash d'avant>` (perd les modifs non commitées) |

---

## 12. Dépannage

| Symptôme | Cause probable | Action |
|---|---|---|
| `Password authentication is not supported` | `origin` en HTTPS | `git remote set-url origin git@github.com:<user>/<repo>.git` |
| `Permission denied (publickey)` | mauvaise clé ou clé non enregistrée | §1.2 : `ssh -vT`, ajouter la clé publique au compte |
| `Permission to <owner>/<repo> denied` au push | `origin` pointe sur le dépôt d'origine, pas sur le fork | `git remote set-url origin` vers le fork |
| `rejected … non-fast-forward` | historique réécrit ou distant plus avancé | `git fetch`, vérifier, puis `git push --force-with-lease` si c'est ta branche |
| Échec « DCO » dans la CI | commit sans `Signed-off-by` ou email différent | §5.1 / §5.2 ; vérifier `git config user.email` |
| Échec « lint » (uncrustify, cpplint) | style non conforme | §3 : `ament_uncrustify --reformat`, corriger cpplint à la main |
| Mauvais email d'auteur | `includeIf` non appliqué | corriger la config, puis `git commit --amend --reset-author -s --no-edit` |
| Fichier parasite commité | `git add .` | `git restore --staged <f>` (avant commit) ou `git rm --cached <f>` + amend |
| Erreur bash près de `newline` | `<base>` tapé littéralement | remplacer par la vraie branche |
| Conflit pendant un rebase ou un cherry-pick | fichiers modifiés des deux côtés | éditer, `git add`, `--continue` (ou `--abort`) |

---

## 13. Checklist avant d'ouvrir (ou de mettre à jour) la PR

- [ ] `origin` = fork (SSH), `upstream` = dépôt d'origine.
- [ ] Branche créée depuis `upstream/<base>`, à jour (rebase fait).
- [ ] `git log --oneline upstream/<base>..HEAD` : seulement mes commits.
- [ ] `git diff --stat upstream/<base>...HEAD` : seulement les fichiers voulus, pas de code de debug.
- [ ] Test ajouté, échoue sans le correctif, passe avec.
- [ ] Build, tests et linters (`ament_*`) passent en local.
- [ ] Chaque commit a son `Signed-off-by` (si le DCO est exigé).
- [ ] Branche cible vérifiée (dernières PR fusionnées).
- [ ] Description rédigée (résumé, cause, correctif, test, reproduction, limites).
- [ ] Remarques annexes mises en issues séparées.
- [ ] Après réécriture d'historique : `git push --force-with-lease`, jamais `--force`.

---

## Annexe : cas en cours (opennav_coverage)

- Dépôt : `open-navigation/opennav_coverage`, branche de travail `fix/swath_end` partie de `jazzy-v2`.
- Correctif : `toCoveragePathMsg(const Path &, …)` dans `utils.hpp` : la fin d'un swath se calcule avec
  `PathState::atEnd()` (point de départ + longueur, avec `dir`), et non avec `state.point`.
- Test : `TesttoCoveragePathMsgSwathEndPoints` dans `test_utils.cpp`.
- Limite à mentionner : cas GPS (la conversion de CRS recalcule l'angle mais garde `dir`, donc un état
  BACKWARD tomberait du mauvais côté ; seuls des états FORWARD sont émis aujourd'hui).
- Statut : PR approuvée ; rétroportages demandés vers `ros2` et `lyrical` (§8).
- Issue séparée possible : `return` manquant après `terminate_current(result)` quand `validateGoal`
  échoue dans `computeCoveragePath()` du serveur row.