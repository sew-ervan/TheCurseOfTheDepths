# --- VARIABLES ---

# Nom du compilateur
CXX = g++

# Options de compilation (C++17, Warnings, Optimisation O2, NDEBUG = build release,
# LTO = optimisation inter-fichiers (whole-program) à l'édition de liens)
CXXFLAGS = -std=c++17 -Wall -Wextra -O2 -DNDEBUG -flto

# Bibliothèques SFML à lier (sfml-main fait le pont WinMain -> main, requis avec -mwindows)
LIBS = -lsfml-main -lsfml-graphics -lsfml-window -lsfml-system -lsfml-audio

# -mwindows : application graphique Windows (pas de fenêtre de console au lancement)
# -flto : doit aussi être présent à l'édition de liens pour activer la LTO
LDFLAGS = -mwindows -flto

# Nom de l'exécutable final
TARGET = TheCurseOfTheDepths

# Dossiers
SRC_DIR = src
OBJ_DIR = obj

# Liste des fichiers sources (.cpp) et des objets (.o)
SRC = $(wildcard $(SRC_DIR)/*.cpp)
OBJ = $(SRC:$(SRC_DIR)/%.cpp=$(OBJ_DIR)/%.o)

# Ressource Windows (icone + metadonnees de version)
RES = $(OBJ_DIR)/app_res.o

# --- RÈGLES ---

# Règle par défaut : compiler le projet
all: $(TARGET)

# Liaison de l'exécutable final
$(TARGET): $(OBJ) $(RES)
	@echo "🔗 Liaison de l'exécutable : $@"
	$(CXX) $(OBJ) $(RES) -o $(TARGET) $(LDFLAGS) $(LIBS)
	@echo "Terminé !"

# Compilation de la ressource Windows (.rc -> .o via windres)
$(RES): app.rc assets/icon.ico | $(OBJ_DIR)
	@echo " Ressource Windows (icone + version)"
	windres app.rc -O coff -o $(RES)

# Compilation de chaque fichier .cpp en .o
$(OBJ_DIR)/%.o: $(SRC_DIR)/%.cpp | $(OBJ_DIR)
	@echo " Compilation de $<..."
	$(CXX) $(CXXFLAGS) -c $< -o $@

# Création du dossier objet s'il n'existe pas
$(OBJ_DIR):
	mkdir -p $(OBJ_DIR)

# Nettoyage des fichiers temporaires et de l'exécutable
clean:
	@echo "Nettoyage..."
	rm -rf $(OBJ_DIR) $(TARGET)

# Évite les conflits avec des fichiers du même nom
.PHONY: all clean