-- GTA - Gestion des Temps & Activités
-- Script de création de la base de données PostgreSQL "gestion_activite"
-- Ordre : tables sans dépendance, puis tables dépendantes, contraintes, index, droits.

CREATE TABLE role (
    label VARCHAR(255) PRIMARY KEY
);

CREATE TABLE utilisateur (
    id_utilisateur UUID PRIMARY KEY,
    keycloak_id    VARCHAR(255) UNIQUE,
    nom            VARCHAR(255) NOT NULL,
    prenom         VARCHAR(255) NOT NULL,
    email          VARCHAR(255) NOT NULL UNIQUE,
    telephone      VARCHAR(255),
    ville          VARCHAR(255),
    photo_url      TEXT,
    date_embauche  DATE,
    contrat        VARCHAR(255),
    statut         VARCHAR(255) NOT NULL DEFAULT 'ACTIF',
    id_manager     UUID,
    CONSTRAINT fk_utilisateur_manager FOREIGN KEY (id_manager) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT ck_utilisateur_statut CHECK (statut IN ('ACTIF', 'INACTIF')),
    CONSTRAINT ck_utilisateur_pas_son_propre_manager CHECK (id_manager IS NULL OR id_manager <> id_utilisateur)
);

CREATE TABLE occuper (
    id_utilisateur UUID NOT NULL,
    label          VARCHAR(255) NOT NULL,
    PRIMARY KEY (id_utilisateur, label),
    CONSTRAINT fk_occuper_utilisateur FOREIGN KEY (id_utilisateur) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT fk_occuper_role FOREIGN KEY (label) REFERENCES role (label)
);

CREATE TABLE client (
    id_client UUID PRIMARY KEY,
    nom       VARCHAR(255) NOT NULL,
    statut    VARCHAR(255) NOT NULL DEFAULT 'ACTIF',
    CONSTRAINT ck_client_statut CHECK (statut IN ('ACTIF', 'INACTIF'))
);

CREATE TABLE projet (
    id_projet   UUID PRIMARY KEY,
    code_projet VARCHAR(255),
    nom_projet  VARCHAR(255) NOT NULL,
    description VARCHAR(255),
    date_debut  DATE,
    date_fin    DATE,
    statut      VARCHAR(255) NOT NULL DEFAULT 'ACTIF',
    client_id   UUID,
    CONSTRAINT fk_projet_client FOREIGN KEY (client_id) REFERENCES client (id_client),
    CONSTRAINT ck_projet_statut CHECK (statut IN ('ACTIF', 'CLOS')),
    CONSTRAINT ck_projet_dates CHECK (date_fin IS NULL OR date_debut IS NULL OR date_debut <= date_fin)
);

CREATE TABLE affectation (
    id_affectation UUID PRIMARY KEY,
    date_debut     DATE NOT NULL,
    date_fin       DATE NOT NULL,
    charge         DOUBLE PRECISION,
    utilisateur_id UUID NOT NULL,
    projet_id      UUID NOT NULL,
    CONSTRAINT fk_affectation_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT fk_affectation_projet FOREIGN KEY (projet_id) REFERENCES projet (id_projet),
    CONSTRAINT ck_affectation_dates CHECK (date_debut <= date_fin),
    CONSTRAINT ck_affectation_charge CHECK (charge IS NULL OR charge >= 0)
);

CREATE TABLE cra (
    idcra           UUID PRIMARY KEY,
    mois            INTEGER NOT NULL,
    annee           INTEGER NOT NULL,
    date_soumission DATE,
    date_validation DATE,
    statut          VARCHAR(255) NOT NULL DEFAULT 'BROUILLON',
    motif_refus     VARCHAR(255),
    utilisateur_id  UUID NOT NULL,
    CONSTRAINT fk_cra_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT ck_cra_mois CHECK (mois BETWEEN 1 AND 12),
    CONSTRAINT ck_cra_statut CHECK (statut IN ('BROUILLON', 'SOUMIS', 'VALIDE', 'REFUSE')),
    CONSTRAINT uq_cra_utilisateur_periode UNIQUE (utilisateur_id, annee, mois)
);

CREATE TABLE ligne_cra (
    id_ligne             UUID PRIMARY KEY,
    date                 DATE NOT NULL,
    duree                DOUBLE PRECISION NOT NULL,
    description_activite VARCHAR(255),
    cra_id               UUID NOT NULL,
    projet_id            UUID NOT NULL,
    CONSTRAINT fk_ligne_cra_cra FOREIGN KEY (cra_id) REFERENCES cra (idcra) ON DELETE CASCADE,
    CONSTRAINT fk_ligne_cra_projet FOREIGN KEY (projet_id) REFERENCES projet (id_projet),
    CONSTRAINT ck_ligne_cra_duree CHECK (duree > 0 AND duree <= 1)
);

CREATE TABLE type_conge (
    id_type         UUID PRIMARY KEY,
    libelle         VARCHAR(255) NOT NULL,
    mode_decompte   VARCHAR(255) NOT NULL,
    acquis_mensuel  DOUBLE PRECISION,
    CONSTRAINT ck_type_conge_mode CHECK (mode_decompte IN ('Jours ouvrés', 'Jours calendaires')),
    CONSTRAINT ck_type_conge_acquis CHECK (acquis_mensuel IS NULL OR acquis_mensuel >= 0)
);

CREATE TABLE demande_conge (
    id_demande     UUID PRIMARY KEY,
    date_demande   DATE NOT NULL,
    date_debut     DATE NOT NULL,
    date_fin       DATE NOT NULL,
    nombre_jours   DOUBLE PRECISION NOT NULL,
    motif          VARCHAR(255),
    statut         VARCHAR(255) NOT NULL DEFAULT 'EN_ATTENTE',
    utilisateur_id UUID NOT NULL,
    type_conge_id  UUID NOT NULL,
    CONSTRAINT fk_demande_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT fk_demande_type FOREIGN KEY (type_conge_id) REFERENCES type_conge (id_type),
    CONSTRAINT ck_demande_statut CHECK (statut IN ('EN_ATTENTE', 'VALIDE', 'REFUSE', 'ANNULE')),
    CONSTRAINT ck_demande_dates CHECK (date_debut <= date_fin),
    CONSTRAINT ck_demande_jours CHECK (nombre_jours > 0)
);

CREATE TABLE solde_conge (
    id_solde       UUID PRIMARY KEY,
    annee          INTEGER NOT NULL,
    acquis         DOUBLE PRECISION NOT NULL DEFAULT 0,
    pris           DOUBLE PRECISION NOT NULL DEFAULT 0,
    restant        DOUBLE PRECISION NOT NULL DEFAULT 0,
    utilisateur_id UUID NOT NULL,
    type_conge_id  UUID NOT NULL,
    CONSTRAINT fk_solde_utilisateur FOREIGN KEY (utilisateur_id) REFERENCES utilisateur (id_utilisateur),
    CONSTRAINT fk_solde_type FOREIGN KEY (type_conge_id) REFERENCES type_conge (id_type),
    CONSTRAINT uq_solde_utilisateur_type_annee UNIQUE (utilisateur_id, type_conge_id, annee)
);

CREATE TABLE calendrier (
    id_calendrier UUID PRIMARY KEY,
    annee         INTEGER NOT NULL UNIQUE
);

CREATE TABLE jour_ferie (
    id_jour       UUID PRIMARY KEY,
    date          DATE NOT NULL,
    libelle       VARCHAR(255) NOT NULL,
    calendrier_id UUID NOT NULL,
    CONSTRAINT fk_jour_ferie_calendrier FOREIGN KEY (calendrier_id) REFERENCES calendrier (id_calendrier) ON DELETE CASCADE,
    CONSTRAINT uq_jour_ferie_date UNIQUE (calendrier_id, date)
);

CREATE TABLE journal_audit (
    id_audit             UUID PRIMARY KEY,
    date_action          TIMESTAMP NOT NULL,
    auteur               VARCHAR(255) NOT NULL,
    utilisateur_cible_id UUID,
    champ_modifie        VARCHAR(255),
    ancienne_valeur      VARCHAR(255),
    nouvelle_valeur      VARCHAR(255),
    motif                VARCHAR(255) NOT NULL,
    CONSTRAINT fk_audit_utilisateur FOREIGN KEY (utilisateur_cible_id) REFERENCES utilisateur (id_utilisateur)
);

CREATE INDEX idx_utilisateur_manager ON utilisateur (id_manager);
CREATE INDEX idx_affectation_utilisateur ON affectation (utilisateur_id, date_debut, date_fin);
CREATE INDEX idx_affectation_projet ON affectation (projet_id);
CREATE INDEX idx_ligne_cra_cra ON ligne_cra (cra_id);
CREATE INDEX idx_ligne_cra_projet ON ligne_cra (projet_id);
CREATE INDEX idx_demande_utilisateur ON demande_conge (utilisateur_id, date_debut, date_fin);
CREATE INDEX idx_demande_statut ON demande_conge (statut);
CREATE INDEX idx_audit_cible ON journal_audit (utilisateur_cible_id, date_action);

-- Utilisateurs et droits d'accès de la base (à exécuter avec un compte administrateur PostgreSQL).
-- Les mots de passe ci-dessous sont des valeurs de démonstration : ne jamais les versionner en production.
CREATE ROLE gta_app LOGIN PASSWORD 'CHANGER_CE_MOT_DE_PASSE';
CREATE ROLE gta_lecture LOGIN PASSWORD 'CHANGER_CE_MOT_DE_PASSE';

GRANT SELECT, INSERT, UPDATE, DELETE ON
    role, utilisateur, occuper, client, projet, affectation, cra, ligne_cra,
    type_conge, demande_conge, solde_conge, calendrier, jour_ferie
TO gta_app;

GRANT SELECT, INSERT ON journal_audit TO gta_app;

GRANT SELECT ON
    role, utilisateur, occuper, client, projet, affectation, cra, ligne_cra,
    type_conge, demande_conge, solde_conge, calendrier, jour_ferie, journal_audit
TO gta_lecture;
