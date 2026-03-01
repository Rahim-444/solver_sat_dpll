open List

(** Ce fichier contient les fonctions à compléter. *)

(** Fonctions utilitaires. *)

(** filter_map : ('a -> 'b option) -> 'a list -> 'b list
   disponible depuis la version 4.08.0 de OCaml dans le module List :
   pour chaque élément de `list', appliquer `filter' :
   - si le résultat est `Some e', ajouter `e' au résultat ;
   - si le résultat est `None', ne rien y ajouter.
   Attention, cette implémentation inverse l'ordre de la liste *)
let filter_map filter list =
  let rec aux list ret =
    match list with
    | []   -> ret
    | h::t -> match (filter h) with
      | None   -> aux t ret
      | Some e -> aux t (e::ret)
  in aux list []

(* Ceci est un exemple de test unitaire pour la fonction filter_map. *)
let%test "filter_map" =
  (filter_map (fun x -> if x mod 2 = 0 then Some (x * 2) else None) [1; 2; 3; 4]) = [8; 4]

(* Voici d'autres exemples de tests unitaires dont vous pouvez vous inspirer pour tester vos fonctions. *)
let rec big_list n acc =
  if n <= 0 then acc else big_list (n-1) (n::acc)

(* On teste d'abord sur une petite liste.*)
let %test "length vide" = (length [] = 0)
let %test "length 1" = (length [1] = 1)
let %test "length 3" = (length [1;2;3] = 3)
(* Puis sur une grande liste pour vérifier qu'il n'y a pas de débordement de pile. *)
let %test "length big" = let big = 10000000 in (length (big_list big []) = big)


(** Voici une proposition de types pour une implémentation simple.
    Vous pouvez éventuellement changer les types dans un deuxième temps. *)
type literal = int
type clause = literal list
type cnf = clause list
type interpretation = int list
type resultat = Sat of interpretation | Unsat

(** Avec ce choix de type cette fonction est l'identité. *)
let cnf_of_int_list_list (l: int list list) : cnf = l

(** print_modele : resultat -> unit afficher le résultat *)
let print_modele: resultat -> unit = function
  | Unsat   -> print_string "UNSAT\n"
  | Sat modele -> print_string "SAT\n";
     let modele_trie = sort (fun i j -> (abs i) - (abs j)) modele in
     List.iter (fun i -> print_int i; print_string " ") modele_trie;
     print_string "0\n"

(** simplifie : literal -> cnf -> cnf 
   Applique la simplification de l'ensemble des clauses en mettant
   le literal l à vrai 
   -Si dans une clause on a le literal l on supprime la clause 
   -Si dans une clause on a le literal -l on supprime ce literal de la clause 
   *)
let simplifie l clauses =
  (* 
    La fonction List.filter_map parcourt chaque sous-clause de la CNF donnée en
    paramètres et lui applique la fonction qui  :
    - Si la sous-clause contient le literal l, renvoie None et la clause est
    supprimé car elle est déjà satisfaite.
    - Sinon renvoie Some de la sous_clause filtrée avec le List.filter ,qui nous
    permet de supprimer toutes les occurrences de -l.
  *)
  List.filter_map (function sous_clause -> 
    if (List.exists((=)l) sous_clause) then None 
    else Some (List.filter ( fun x -> x <> -l) sous_clause )) clauses 
(* Tests unitaire pour la fonction simplifie*)


let%test "simplifie supprime les clauses contenant l" = let cnf = [[1;2]; [3;-1]; [2;-3]; [1]] in simplifie 1 cnf = [[3]; [2;-3]]
let%test "simplifie retire les -l dans les autres clauses" = let cnf = [[1;-2]; [-1;3]; [2;-3]; [-2;4]] in simplifie 2 cnf = [[1]; [-1;3]; [4]]
let%test "simplifie ne modifie pas quand ni l ni -l n'apparaissent" = let cnf = [[3;4]; [5;6]] in simplifie 1 cnf = [[3;4]; [5;6]]
let%test "simplifie supprime toutes les clauses contenant uniquement l" = let cnf = [[1]; [1;2]; [1;3]] in simplifie 1 cnf = []
let%test "simplifie rend certaines clauses vides après suppression de -l" = let cnf = [[-1]; [-1;2]] in simplifie 1 cnf = [[]; [2]]
let%test "simplifie correctement un mélange de clauses" = let cnf = [[1;3]; [2;-1]; [4;-2]; [1]; [-1;-3;5]] in simplifie 1 cnf = [[2];[4;-2]; [-3;5]]
let%test "simplifie avec un littéral négatif supprime clauses contenant -l" = let cnf = [[1;-2]; [-1;3]; [2;-3]; [-2;4]] in simplifie (-2) cnf = [[-1;3];[-3]]
let%test "simplifie CNF vide renvoie CNF vide" = simplifie 1 [] = []
let%test "simplifie gère les doublons de littéraux" = let cnf = [[1;1;2]; [-1;-1;3]; [2;-2;4]] in simplifie 1 cnf = [[3];[2;-2;4]]
let%test "simplifie conserve les clauses totalement indépendantes" = let cnf = [[4;5]; [6;7]; [-8;9]] in simplifie 3 cnf = [[4;5]; [6;7]; [-8;9]]

(** solveur_split_rec : cnf -> interpretation -> resultat
   exemple d'utilisation de `simplifie' cette fonction ne doit pas être modifiée, sauf si vous changez 
   le type de la fonction simplifie *)
let rec solveur_split_rec clauses interpretation =
  (* l'ensemble vide de clauses est satisfiable *)
  if clauses = [] then Sat interpretation else
  (* la clause vide n'est jamais satisfiable *)
  if mem [] clauses then Unsat else
  (* branchement *) 
  let l = hd (hd clauses) in
  let branche = solveur_split_rec (simplifie l clauses) (l::interpretation) in
  match branche with
  | Unsat -> solveur_split_rec (simplifie (-l) clauses) ((-l)::interpretation)
  | _    -> branche

let solveur_split clauses = solveur_split_rec clauses []

(** Solveur dpll récursif *)

(** pur : cnf -> literal option
    - si `clauses' contient au moins un littéral pur, retourne
      le premier littéral pur ;
    - sinon renvoie None *)
let pur clauses = 
      let rec remove_dups list =
        match list with 
        | [] -> None
        | x::y -> 
            (* on vérifie si la négation du premier élement est dans le reste
               de la liste *)
            if List.exists ((=) (-x)) y then
              (* si c'est le cas on l'enlève de la liste et on continue la
                 recherche *)
              remove_dups (List.filter (function value -> value != -x && value != x) y)
            else 
              (* sinon on a trouvé un literal pur *)
              Some x
      in
      (* on convertie  (liste des listes) vers une liste ex: [[1;2];[-1]] -> [1;2;-1]*)
      remove_dups (List.flatten clauses)

let%test "pur" =
  pur [[1; 2; -3]; [2; 3]; [-1; 4]] = Some 2
let%test "pur_2" =
  pur [[1; -1]; [2; -2]; [3; -3]] = None
let%test "pur_multiple" =
  pur [[1; -2]; [2; 3]; [-1; 4; 5]] = Some 3
let%test "pur_negative" =
  pur [[-3; 2]; [1; -2]; [-1]] = Some (-3)
let%test "pur_vide" =
  pur [] = None
let%test "pur_clauses_vide" =
  pur [[]; [2; 3]; [1]] = Some 2
let%test "pur_duplicate" =
  pur [[1; 1; 1]; [-1; 2]; [2]] = Some 2
let%test "pur_2" =
  pur [[1; -1]; [2; -2]; [3; -3]] = None
let%test "pur_3" =
  pur [[-1; 2]; [1; 3]; [-2; -3]; [5]] = Some 5
let%test "pur_4" =
  pur [[1; 2]; [-1; 3]] = Some 2
let%test "pur_dernier" =
  pur [[1; -1]; [2; -2]; [10]] = Some 10



(** 
  [unitaire cnf] recherche une clause unitaire (une clause contenant exactement un littéral)
  dans la formule CNF donnée.
  
  unitaire : cnf -> literal option

  Si une telle clause existe, la fonction renvoie [Some literal] de la premiere
    clause avec un seul littéral
  sinon [None].
**)
let rec unitaire clauses =
  match clauses with
  (* Si la liste des clauses est vide, il n'y a pas de clause unitaire. *)
  | [] -> None
  (* Si la première clause contient exactement un littéral, on retourne ce littéral. *)
  | [x]::_ -> Some x
  (* Sinon, on continue à chercher dans le reste des clauses. *)
  | _::reste -> unitaire reste

let%test "unitaire 1" = (unitaire [[1]; [2; 3]; [-1; 4]] = Some 1)
let%test "unitaire 2 options" = (unitaire [[2;3]; [3]; [2]] = Some 3)
let%test "unitaire None" = (unitaire [[2;3]; [3;2]; [1;2]] = None)
let%test "unitaire liste vide" = (unitaire [] = None)
let%test "unitaire avec des clauses vide" = (unitaire [[]; [2;3];[1]] = Some 1)



(*

dpll_or : resultat -> resultat -> resultat

Fonction dpll_or qui combine les deux appels récursifs du solveur dpll.
Si la première renvoie Unsat , on prend la deuxième branche , 
sinon on garde le résultat de SAT directement 

*)
let dpll_or a b = match a with 
|Unsat -> b 
|Sat _ -> a 

(*
 choisi_literal : cnf -> literal

 Cette fonction choisi un literal à simplifier lorsqu'il n'y a pas de clause unitaire
 ni de litéral pur .

 Elle va choisir le litéral dans la clause qui a la plus petite longueur .
*)
let choisi_literal clauses =
  let shortest = List.fold_left (fun first second -> if List.length second < List.length
  first then second else first) (List.hd clauses ) clauses 
  in List.hd shortest 

(**

solveur_dpll_rec : cnf -> interpretation -> resultat

Cette fonction prend en entrée une cnf et une interprétation (la liste des littéraux assignés)
et renvoie un résultat

*)

let rec solveur_dpll_rec clauses interpretation =
  match clauses with
  (*Cas de base : plus de clause à satisfaire -> formule satisfiable*)
  |[] -> Sat interpretation
  (*Si il y'a une clause vide -> formule satisfiable*)
  |_ -> if List.exists ((=) []) clauses then Unsat  else 
    match unitaire clauses with
    (*S'il y'a une clause unitaire on simplifie le literal de cette clause et on refait solveur_dpll_rec sur la cnf simplifié *)
    |Some x -> solveur_dpll_rec (simplifie x clauses)  (x :: interpretation)
    (*S'il n'y a pas de clause unitaire ,  on cherche un literal pur*)
    |None -> match pur clauses with
    (*S'il y'a un literal pur on le simplifie et on refait solveur_dpll_rec sur la cnf simplifié*)
            |Some x -> solveur_dpll_rec (simplifie x clauses) (x::interpretation) 
    (*S'il y'en a pas on choisi un literal grâce à la fonction implémentée juste avant et on explore les deux branches *) 
            |None -> let x = choisi_literal clauses in
             let clauses_true = simplifie x clauses in
             let clauses_false = simplifie (-x) clauses in
             dpll_or
               (solveur_dpll_rec clauses_true (x :: interpretation))
               (solveur_dpll_rec clauses_false ((-x) :: interpretation))
            



  

let solveur_dpll clauses = solveur_dpll_rec clauses []
