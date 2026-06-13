import math


def calcul_progression(progression_initiale, difficulte):
    alpha = 0.5
    beta = 4
    charlie = 110

    progression_finale = (
        progression_initiale
        + beta * math.exp(alpha * difficulte)
        * (1 - progression_initiale / charlie)
    )
    return progression_finale


#Fonctionnement :
#au moment de l'accomplissement d'une tâche, on recupere le pilier/sous pilier et le niveau de difficulté de la mission
#Appeler dans la bdd le dernier niveau de progression de l'utilisateur pour ce pillier/sous pilier
#Appeler la fonction calcul_progression avec le niveau de progression recuperé dans la bdd et la difficulté de la mission
#Mettre à jour la bdd avec le nouveau niveau de progression



#Explications des hyperparametres: : 
#Alpha est le parametre qui definit le coté exponentielle de la progression en fonction de la difficulté
#Beta est le parametre qui definit la vitesse de progression
#Charlie est le parametre qui definit le cote exponentielle inversé de la progession en fonction de l'avancement.