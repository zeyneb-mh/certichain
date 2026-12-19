# Blockchain — contrat CertiChain

## Rôle du contrat

Le contrat `contracts/contracts/CertiChain.sol` (Solidity 0.8.24) est le registre public des diplômes. Il garde la trace de chaque diplôme émis, de l'université qui l'a émis et de sa révocation éventuelle. Personne ne peut modifier ce registre en cachette, ni même notre serveur.

| Acteur | Fonctions | Rôle |
|---|---|---|
| Ministère (autorité) | `addIssuer`, `removeIssuer`, `transferAuthority` | Accrédite une université, lui retire son accréditation, ou transmet son rôle d'autorité |
| Université accréditée | `issue`, `issueBatch`, `revoke` | Inscrit l'empreinte d'un diplôme (ou de toute une promotion) et peut révoquer ses propres diplômes avec un motif |
| Tout le monde | `verify` | Vérifie gratuitement un diplôme : existe-t-il, qui l'a émis, est-il révoqué, l'université est-elle toujours accréditée |

Une université non accréditée ne peut rien émettre, et une université ne peut révoquer que ses propres diplômes.

## Pourquoi seules les empreintes sont publiques

Une blockchain est publique et rien ne peut y être effacé. On n'y met donc jamais le nom, les notes ou la date de naissance de l'étudiant. Le backend calcule une empreinte du diplôme (la racine d'un arbre de Merkle, en keccak256), et seule cette empreinte de 32 octets est inscrite sur la blockchain.

Pour vérifier un diplôme, le serveur recalcule l'empreinte et la compare à celle du contrat. Si un seul caractère du diplôme a changé, l'empreinte ne correspond plus et le verdict est « Falsifié ».

## Déploiement sur Polygon Amoy

Le contrat est déployé sur Polygon Amoy, le réseau de test public de Polygon (chaîne 80002). Les transactions y sont payées avec des POL de test, gratuits.

- Adresse du contrat : `0x78CaeD999438724c374Bbf16669C8Ff080279757`
- Voir le contrat et ses transactions : https://amoy.polygonscan.com/address/0x78CaeD999438724c374Bbf16669C8Ff080279757
- Pour redéployer : `cd contracts && npm install && npm run deploy:amoy`

La clé privée du portefeuille reste dans `contracts/.env`, qui n'est jamais publié sur GitHub.

## Tests

Commande : `cd contracts && npx hardhat test`

1. Une université accréditée émet un diplôme vérifiable
2. Une université non accréditée est refusée
3. Un même diplôme ne peut pas être émis deux fois
4. Seule l'autorité peut accréditer une université
5. La révocation se fait avec un motif, et seulement par l'université qui a émis le diplôme
6. Une promotion entière peut être émise en une seule transaction
7. Un diplôme inconnu est signalé comme inexistant
8. Le retrait d'une accréditation se voit à la vérification

Les 8 tests passent.