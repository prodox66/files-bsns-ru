-- Schema only. Shared records come from the WordPress plugin.
CREATE TABLE "Models" ("ID" INTEGER NOT NULL, "FileName" TEXT, "Category" TEXT, "FileFormat" TEXT, "Quantization" TEXT, "DownloadUrl" TEXT, "DownloadSource" TEXT, SHA256 VARCHAR(64) COLLATE NOCASE
        CHECK (SHA256 IS NULL OR (length(SHA256)=64 AND length(CAST(SHA256 AS BLOB))=64
        AND SHA256 NOT GLOB '*[^0-9A-Fa-f]*')), PRIMARY KEY ("ID"));
CREATE TABLE "Clip" ("ID" INTEGER NOT NULL, "FileName" TEXT, "Category" TEXT, "FileFormat" TEXT, "Quantization" TEXT, "DownloadUrl" TEXT, "DownloadSource" TEXT, PRIMARY KEY ("ID"));
CREATE TABLE "Vae" ("ID" INTEGER NOT NULL, "FileName" TEXT, "Category" TEXT, "FileFormat" TEXT, "Quantization" TEXT, "DownloadUrl" TEXT, "DownloadSource" TEXT, PRIMARY KEY ("ID"));
CREATE TABLE "Lora" ("ID" INTEGER NOT NULL, "FileName" TEXT, "Category" TEXT, "FileFormat" TEXT, "Quantization" TEXT, "DownloadUrl" TEXT, "DownloadSource" TEXT, PRIMARY KEY ("ID"));
CREATE TABLE "Presets" ("ID" INTEGER NOT NULL, "PresetName" TEXT, "ModelID" INTEGER, "VaeID" INTEGER, "Steps" INTEGER, "Cfg" REAL, "SamplerName" TEXT, "SchedulerName" TEXT, "Denoise" REAL, "StartStep" INTEGER, "EndStep" INTEGER, "WeightDtype" TEXT, "ClipType" TEXT, "ClipDevice" TEXT, "Family" TEXT, "WorkflowSource" TEXT, "SourceList" TEXT, "DefinitionJson" TEXT, PRIMARY KEY ("ID"), FOREIGN KEY ("ModelID") REFERENCES "Models" (ID), FOREIGN KEY ("VaeID") REFERENCES "Vae" (ID));
CREATE TABLE "PresetClip" ("PresetID" INTEGER NOT NULL, "ClipID" INTEGER, "SlotNo" INTEGER NOT NULL, PRIMARY KEY ("PresetID","SlotNo"), FOREIGN KEY ("PresetID") REFERENCES "Presets" (ID), FOREIGN KEY ("ClipID") REFERENCES "Clip" (ID));
CREATE TABLE "PresetLora" ("PresetID" INTEGER NOT NULL, "LoraID" INTEGER, "ModeKey" TEXT NOT NULL, "OrderNo" INTEGER NOT NULL, "ModelStrength" REAL, "ClipStrength" REAL, PRIMARY KEY ("PresetID","ModeKey","OrderNo"), FOREIGN KEY ("PresetID") REFERENCES "Presets" (ID), FOREIGN KEY ("LoraID") REFERENCES "Lora" (ID));
CREATE TABLE "Tabs" ("ID" INTEGER NOT NULL, "TabKey" TEXT, "TabName" TEXT, "TabGroup" TEXT, "OrderNo" INTEGER, "FormKind" TEXT, "OperationMode" TEXT, "CollectionKey" TEXT, "ScenarioKey" TEXT, "DefaultProfileKey" TEXT, "SourceList" TEXT, "TabOptionsJson" TEXT, PRIMARY KEY ("ID"));
CREATE TABLE "Scenarios" ("ID" INTEGER NOT NULL, "TabID" INTEGER, "PresetID" INTEGER, "ScenarioName" TEXT, "ProfileKey" TEXT, "WorkflowKey" TEXT, "AdapterKey" TEXT, "IsEnabled" INTEGER, "IsDefault" INTEGER, "OrderNo" INTEGER, "SourceList" TEXT, "DisabledReason" TEXT, PRIMARY KEY ("ID"), FOREIGN KEY ("TabID") REFERENCES "Tabs" (ID), FOREIGN KEY ("PresetID") REFERENCES "Presets" (ID));
CREATE TABLE "ModelAlternatives" ("ID" INTEGER NOT NULL, "OriginalID" INTEGER, "ReplacementID" INTEGER, "AlternateName" TEXT, "RelationType" TEXT, "Evidence" TEXT, PRIMARY KEY ("ID"), FOREIGN KEY ("OriginalID") REFERENCES "Models" (ID), FOREIGN KEY ("ReplacementID") REFERENCES "Models" (ID));
CREATE TABLE "ClipAlternatives" ("ID" INTEGER NOT NULL, "OriginalID" INTEGER, "ReplacementID" INTEGER, "AlternateName" TEXT, "RelationType" TEXT, "Evidence" TEXT, PRIMARY KEY ("ID"), FOREIGN KEY ("OriginalID") REFERENCES "Clip" (ID), FOREIGN KEY ("ReplacementID") REFERENCES "Clip" (ID));
CREATE TABLE "VaeAlternatives" ("ID" INTEGER NOT NULL, "OriginalID" INTEGER, "ReplacementID" INTEGER, "AlternateName" TEXT, "RelationType" TEXT, "Evidence" TEXT, PRIMARY KEY ("ID"), FOREIGN KEY ("OriginalID") REFERENCES "Vae" (ID), FOREIGN KEY ("ReplacementID") REFERENCES "Vae" (ID));
CREATE TABLE ReferenceRoles (
    ID INTEGER PRIMARY KEY, RoleKey TEXT NOT NULL UNIQUE
);
CREATE TABLE ReferenceSubjects (
    ID INTEGER PRIMARY KEY, SubjectKey TEXT NOT NULL UNIQUE
);
CREATE TABLE ReferencePolicies (
    ID INTEGER PRIMARY KEY, PolicyKey TEXT NOT NULL UNIQUE,
    AllowMultiple INTEGER NOT NULL CHECK (AllowMultiple IN (0, 1)),
    MaxInputImages INTEGER CHECK (MaxInputImages >= 0)
);
CREATE TABLE ReferencePolicyRoles (
    PolicyID INTEGER NOT NULL REFERENCES ReferencePolicies(ID),
    RoleID INTEGER NOT NULL REFERENCES ReferenceRoles(ID),
    SortOrder INTEGER NOT NULL,
    PRIMARY KEY (PolicyID, RoleID), UNIQUE (PolicyID, SortOrder)
);
CREATE TABLE ReferencePolicySlots (
    PolicyID INTEGER NOT NULL, SlotNo INTEGER NOT NULL CHECK (SlotNo > 0), RoleID INTEGER NOT NULL,
    IsPrimary INTEGER NOT NULL CHECK (IsPrimary IN (0, 1)),
    IsFixed INTEGER NOT NULL CHECK (IsFixed IN (0, 1)),
    IsRequired INTEGER NOT NULL CHECK (IsRequired IN (0, 1)),
    PRIMARY KEY (PolicyID, SlotNo),
    FOREIGN KEY (PolicyID, RoleID) REFERENCES ReferencePolicyRoles(PolicyID, RoleID)
);
CREATE TABLE TabReferencePolicies (
    TabID INTEGER NOT NULL REFERENCES Tabs(ID), SubjectID INTEGER NOT NULL REFERENCES ReferenceSubjects(ID),
    PolicyID INTEGER NOT NULL REFERENCES ReferencePolicies(ID),
    PRIMARY KEY (TabID, SubjectID)
);
CREATE TABLE PresetReferencePolicies (
    PresetID INTEGER PRIMARY KEY REFERENCES Presets(ID),
    MaxInputImages INTEGER CHECK (MaxInputImages >= 0),
    RestrictRoles INTEGER NOT NULL CHECK (RestrictRoles IN (0, 1))
);
CREATE TABLE PresetReferenceRoles (
    PresetID INTEGER NOT NULL REFERENCES PresetReferencePolicies(PresetID),
    RoleID INTEGER NOT NULL REFERENCES ReferenceRoles(ID), PRIMARY KEY (PresetID, RoleID)
);
CREATE TABLE TabGroups (
    ID INTEGER PRIMARY KEY, GroupKey TEXT NOT NULL UNIQUE,
    Label TEXT NOT NULL, SortOrder INTEGER NOT NULL UNIQUE
);
CREATE TABLE TabGroupTabs (
    GroupID INTEGER NOT NULL REFERENCES TabGroups(ID),
    TabID INTEGER NOT NULL UNIQUE REFERENCES Tabs(ID),
    SortOrder INTEGER NOT NULL,
    PRIMARY KEY (GroupID, TabID), UNIQUE (GroupID, SortOrder)
);
CREATE TABLE MaterialGroups (
    ID INTEGER PRIMARY KEY, GroupKey TEXT NOT NULL UNIQUE, Label TEXT NOT NULL, SortOrder INTEGER NOT NULL UNIQUE
);
CREATE TABLE Materials (
    ID INTEGER PRIMARY KEY, MaterialKey TEXT NOT NULL UNIQUE, Label TEXT NOT NULL, PromptPhrase TEXT NOT NULL,
    GroupID INTEGER NOT NULL REFERENCES MaterialGroups(ID), SortOrder INTEGER NOT NULL UNIQUE
);
CREATE TABLE MaterialPromptScopes (
    ID INTEGER PRIMARY KEY, ScopeKey TEXT NOT NULL UNIQUE
);
CREATE TABLE MaterialPromptScopeRelationships (
    MaterialID INTEGER NOT NULL REFERENCES Materials(ID), ScopeID INTEGER NOT NULL REFERENCES MaterialPromptScopes(ID),
    SortOrder INTEGER NOT NULL, PRIMARY KEY (MaterialID, ScopeID), UNIQUE (MaterialID, SortOrder)
);
CREATE TABLE Parts (
    ID INTEGER PRIMARY KEY, PartKey TEXT NOT NULL UNIQUE, Label TEXT NOT NULL
);
CREATE TABLE SubjectPartRelationships (
    SubjectID INTEGER NOT NULL REFERENCES ReferenceSubjects(ID), PartID INTEGER NOT NULL REFERENCES Parts(ID),
    SortOrder INTEGER NOT NULL, PRIMARY KEY (SubjectID, PartID), UNIQUE (SubjectID, SortOrder)
);
CREATE TABLE SubjectPartMaterialRelationships (
    SubjectID INTEGER NOT NULL, PartID INTEGER NOT NULL, MaterialID INTEGER NOT NULL REFERENCES Materials(ID),
    PRIMARY KEY (SubjectID, PartID, MaterialID),
    FOREIGN KEY (SubjectID, PartID) REFERENCES SubjectPartRelationships(SubjectID, PartID)
);
CREATE TABLE ReferenceMethods (
    ID INTEGER PRIMARY KEY, MethodKey TEXT NOT NULL UNIQUE
);
CREATE TABLE ReferenceMethodProviders (
    ID INTEGER PRIMARY KEY, RoleID INTEGER NOT NULL REFERENCES ReferenceRoles(ID),
    ProviderKey TEXT NOT NULL, Label TEXT NOT NULL, Note TEXT NOT NULL,
    IsPrimary INTEGER NOT NULL CHECK (IsPrimary IN (0,1)), SortOrder INTEGER NOT NULL,
    UNIQUE (RoleID, ProviderKey), UNIQUE (RoleID, SortOrder)
);
CREATE TABLE ReferenceProviderMethodRelationships (
    ProviderID INTEGER NOT NULL REFERENCES ReferenceMethodProviders(ID),
    MethodID INTEGER NOT NULL REFERENCES ReferenceMethods(ID), SortOrder INTEGER NOT NULL,
    PRIMARY KEY (ProviderID, MethodID), UNIQUE (ProviderID, SortOrder)
);
CREATE TABLE ReferenceProviderPresetRelationships (
    ProviderID INTEGER NOT NULL REFERENCES ReferenceMethodProviders(ID),
    PresetID INTEGER NOT NULL REFERENCES Presets(ID), ProfileKey TEXT NOT NULL, SortOrder INTEGER NOT NULL,
    PRIMARY KEY (ProviderID, PresetID, ProfileKey), UNIQUE (ProviderID, SortOrder)
);
CREATE TABLE GenerationBackends (
    ID INTEGER PRIMARY KEY, BackendKey TEXT NOT NULL UNIQUE, Label TEXT NOT NULL
);
CREATE TABLE AdditionalNodes (
    ID INTEGER PRIMARY KEY, NodeClass TEXT NOT NULL UNIQUE
);
CREATE TABLE BackendAdditionalNodeRelationships (
    BackendID INTEGER NOT NULL REFERENCES GenerationBackends(ID),
    NodeID INTEGER NOT NULL REFERENCES AdditionalNodes(ID), PRIMARY KEY (BackendID, NodeID)
);
CREATE TABLE ReferenceMethodAdditionalNodeRelationships (
    MethodID INTEGER NOT NULL REFERENCES ReferenceMethods(ID),
    BackendID INTEGER NOT NULL, NodeID INTEGER NOT NULL, PurposeKey TEXT NOT NULL,
    IsRequired INTEGER NOT NULL CHECK (IsRequired IN (0,1)),
    PRIMARY KEY (MethodID, BackendID, NodeID),
    FOREIGN KEY (BackendID, NodeID) REFERENCES BackendAdditionalNodeRelationships(BackendID, NodeID)
);
CREATE TABLE ReferenceMethodLoraRelationships (
    MethodID INTEGER NOT NULL REFERENCES ReferenceMethods(ID),
    LoraID INTEGER NOT NULL REFERENCES Lora(ID), SortOrder INTEGER NOT NULL,
    ModelStrength REAL NOT NULL, ClipStrength REAL NOT NULL,
    PRIMARY KEY (MethodID, SortOrder)
);
CREATE TABLE ScenarioReferenceMethodRelationships (
    ScenarioID INTEGER NOT NULL REFERENCES Scenarios(ID),
    RoleID INTEGER NOT NULL REFERENCES ReferenceRoles(ID),
    MethodID INTEGER NOT NULL REFERENCES ReferenceMethods(ID),
    PRIMARY KEY (ScenarioID, RoleID)
);
CREATE TABLE OnlineProviders(ID INTEGER PRIMARY KEY, ProviderKey TEXT UNIQUE NOT NULL, CredentialProfile TEXT NOT NULL, Adapter TEXT NOT NULL);
CREATE TABLE OnlineModels(ID INTEGER PRIMARY KEY, ModelKey TEXT UNIQUE NOT NULL, Label TEXT NOT NULL);
CREATE TABLE ProviderModels(ID INTEGER PRIMARY KEY,ProviderID INTEGER REFERENCES OnlineProviders NOT NULL,ModelID INTEGER REFERENCES OnlineModels NOT NULL, ApiID TEXT NOT NULL, MaxInputImages INTEGER, SourceMaximumBytes INTEGER,SourceMaximumTotalBytes INTEGER,TransparentBackground INTEGER,MaskedEdit INTEGER,DefaultSize TEXT,MaximumPromptCharacters INTEGER,UNIQUE(ProviderID,ApiID));
CREATE TABLE OnlineOperations(ID INTEGER PRIMARY KEY,ProviderModelID INTEGER REFERENCES ProviderModels NOT NULL,Operation TEXT NOT NULL,IsVisible INTEGER NOT NULL,SortOrder INTEGER NOT NULL,IsDefault INTEGER NOT NULL, IsPrimary integer not null default 0 check(IsPrimary in (0,1)), UNIQUE(ProviderModelID,Operation));
CREATE TABLE OnlineSizes(ProviderModelID INTEGER REFERENCES ProviderModels NOT NULL,SortOrder INTEGER, Size TEXT, PRIMARY KEY(ProviderModelID,SortOrder));
CREATE TABLE TabOnlineOperations(TabID INTEGER REFERENCES Tabs NOT NULL,OperationID INTEGER REFERENCES OnlineOperations NOT NULL, PRIMARY KEY(TabID,OperationID));
CREATE TABLE ImageTools(OperationID INTEGER PRIMARY KEY REFERENCES OnlineOperations,Profile TEXT UNIQUE, Model TEXT, PriceHint TEXT, UsesMask INTEGER,Description TEXT,ActionLabel TEXT);
CREATE TABLE LocalToolPresets(ID INTEGER PRIMARY KEY, Profile TEXT UNIQUE, Operation TEXT, Node TEXT,ModelInput TEXT, Backend TEXT,Label TEXT, SortOrder INTEGER, IsEnabled integer not null default 1 check(IsEnabled in (0,1)), PreferredModel text);
CREATE TABLE ProfileLists(ID INTEGER PRIMARY KEY, ListKey TEXT UNIQUE);
CREATE TABLE ProfileRows(ID INTEGER PRIMARY KEY,ListID INTEGER REFERENCES ProfileLists, SortOrder INTEGER, PresetID INTEGER REFERENCES Presets, UNIQUE(ListID,SortOrder));
CREATE TABLE ProfileFields(RowID INTEGER REFERENCES ProfileRows,Field TEXT,Value TEXT,PRIMARY KEY(RowID,Field));
CREATE TABLE CatalogAttributes(ID INTEGER PRIMARY KEY,Resource TEXT,ParentID INTEGER REFERENCES CatalogAttributes,Field TEXT,Kind TEXT,Value);
CREATE TABLE BasePresets(PresetID INTEGER PRIMARY KEY REFERENCES Presets);
CREATE TABLE ProfileColumns(ListID INTEGER REFERENCES ProfileLists,Position INTEGER,Field TEXT,PRIMARY KEY(ListID,Position));
CREATE TABLE ContextToolTabs(ToolID INTEGER PRIMARY KEY REFERENCES LocalToolPresets, GroupID INTEGER NOT NULL REFERENCES TabGroups, Label TEXT NOT NULL, IsAccent INTEGER NOT NULL DEFAULT 1);
CREATE TABLE ModelCategories(Category TEXT PRIMARY KEY,LoaderPrefix TEXT NOT NULL);
CREATE TABLE PresetMetadata(PresetID INTEGER PRIMARY KEY REFERENCES Presets,RootID INTEGER UNIQUE REFERENCES CatalogAttributes);
CREATE TABLE OnlineToolDefaults(ToolKey TEXT PRIMARY KEY,OperationID INTEGER NOT NULL REFERENCES OnlineOperations);
CREATE TABLE GenerationRuntimeSettings(ID INTEGER PRIMARY KEY CHECK(ID=1),HealthIntervalMs INTEGER NOT NULL CHECK(HealthIntervalMs between 1000 and 3600000));
CREATE TABLE GenerationStatePolicy(StateKey TEXT PRIMARY KEY,FreshMs INTEGER NOT NULL CHECK(FreshMs BETWEEN 1000 AND 3600000), IsCounter INTEGER NOT NULL DEFAULT 0 CHECK(IsCounter IN (0,1)));
CREATE TABLE GenerationStateTriggers(EventKey TEXT, StateKey TEXT NOT NULL, IsEnabled INTEGER NOT NULL DEFAULT 1 CHECK(IsEnabled in (0,1)), ActionKey TEXT NOT NULL DEFAULT 'refresh' CHECK(ActionKey in ('refresh','reset','force')), PRIMARY KEY(EventKey,StateKey));
CREATE TABLE ImageToolPreferences(LocalPresetID INTEGER PRIMARY KEY REFERENCES LocalToolPresets(ID),ImageToolID INTEGER NOT NULL UNIQUE REFERENCES ImageTools(OperationID), LocalFirst INTEGER NOT NULL CHECK(LocalFirst IN (0,1)));
CREATE TABLE PromptCatalogRevision (Revision INTEGER PRIMARY KEY);
CREATE TABLE PromptScenarios (id TEXT PRIMARY KEY, title TEXT NOT NULL);
CREATE TABLE PromptGroups (
    id TEXT PRIMARY KEY, title TEXT NOT NULL, scenario_id TEXT NOT NULL REFERENCES PromptScenarios(id), builtin INTEGER NOT NULL
);
CREATE TABLE PromptEntries (
    id INTEGER PRIMARY KEY, source_id TEXT NOT NULL UNIQUE, type_id INTEGER NOT NULL,
    group_id TEXT REFERENCES PromptGroups(id), title TEXT NOT NULL, content TEXT NOT NULL,
    family TEXT NOT NULL, catalog TEXT NOT NULL, metadata TEXT NOT NULL,
    user_id INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE PromptEntryScenarios (
    entry_id INTEGER NOT NULL REFERENCES PromptEntries(id) ON DELETE CASCADE,
    scenario_id TEXT NOT NULL REFERENCES PromptScenarios(id), position INTEGER NOT NULL,
    PRIMARY KEY (entry_id, scenario_id)
);
CREATE TABLE CloudProviders (
                Provider TEXT PRIMARY KEY NOT NULL, Scope TEXT NOT NULL, ExpiresAt INTEGER NOT NULL
            );
CREATE TABLE CloudModels (
                Provider TEXT NOT NULL REFERENCES CloudProviders(Provider) ON DELETE CASCADE,
                ModelID TEXT NOT NULL, Position INTEGER NOT NULL, DefinitionJson TEXT NOT NULL CHECK (json_valid(DefinitionJson)),
                MaxInputImages INTEGER CHECK (MaxInputImages >= 0),
                PRIMARY KEY (Provider, ModelID)
            );
CREATE TABLE ModelPickerGroups (
    GroupKey TEXT PRIMARY KEY NOT NULL,
    ParentKey TEXT REFERENCES ModelPickerGroups(GroupKey),
    Label TEXT NOT NULL,
    TabID INTEGER UNIQUE REFERENCES Tabs(ID),
    SortOrder INTEGER NOT NULL,
    UNIQUE(ParentKey, SortOrder)
);
CREATE TABLE ModelPickerRoutes (
 Channel TEXT NOT NULL,
 ProviderKey TEXT NOT NULL,
 GroupKey TEXT NOT NULL REFERENCES ModelPickerGroups(GroupKey),
 PRIMARY KEY(Channel,ProviderKey)
);
CREATE TABLE PromptHelpers (
 id TEXT PRIMARY KEY, title TEXT NOT NULL
);
CREATE TABLE PromptHelperGroups (
 helper_id TEXT NOT NULL REFERENCES PromptHelpers(id), group_id TEXT NOT NULL REFERENCES PromptGroups(id),
 field_key TEXT NOT NULL, label TEXT NOT NULL, position INTEGER NOT NULL, changes_view INTEGER NOT NULL,
 PRIMARY KEY(helper_id,field_key)
);
CREATE TABLE PromptHelperTabs (
 helper_id TEXT NOT NULL REFERENCES PromptHelpers(id), tab_id INTEGER NOT NULL REFERENCES Tabs(ID),
 scenario_id TEXT NOT NULL REFERENCES PromptScenarios(id), PRIMARY KEY(helper_id,tab_id)
);
CREATE TABLE Ideogram46QaTabs (
    TabKey TEXT PRIMARY KEY REFERENCES Tabs(TabKey),
    AllowApi INTEGER NOT NULL CHECK (AllowApi IN (0,1))
);
CREATE TABLE Entities(
 ID INTEGER PRIMARY KEY, Kind TEXT NOT NULL, EntityKey TEXT NOT NULL,
 Title TEXT NOT NULL, UNIQUE(Kind,EntityKey));
CREATE TABLE EntityMeta(
 EntityID INTEGER NOT NULL REFERENCES Entities ON DELETE CASCADE,
 MetaKey TEXT NOT NULL, MetaValue TEXT NOT NULL CHECK(json_valid(MetaValue)),
 PRIMARY KEY(EntityID,MetaKey));
CREATE TABLE Relationships(
 ParentID INTEGER NOT NULL REFERENCES Entities ON DELETE CASCADE,
 SubID INTEGER NOT NULL REFERENCES Entities ON DELETE CASCADE,
 Relation TEXT NOT NULL, Slot TEXT NOT NULL DEFAULT '',
 Position INTEGER NOT NULL DEFAULT 0, Enabled INTEGER NOT NULL DEFAULT 1 CHECK(Enabled IN (0,1)),
 CHECK(ParentID<>SubID), PRIMARY KEY(ParentID,SubID,Relation,Slot));
CREATE UNIQUE INDEX TabKeys ON Tabs(TabKey);
CREATE UNIQUE INDEX ScenarioKeys ON Scenarios(TabID, ProfileKey);
CREATE UNIQUE INDEX TabDefaults ON Scenarios(TabID) WHERE IsDefault AND IsEnabled;
CREATE INDEX CatalogResource ON CatalogAttributes(Resource,ID);
CREATE UNIQUE INDEX PrimaryOperation on OnlineOperations(Operation) where IsPrimary=1;
CREATE INDEX entries_family_catalog ON PromptEntries(user_id, family, catalog, id);
CREATE INDEX entry_scenarios_scope ON PromptEntryScenarios(scenario_id, entry_id);
CREATE INDEX IX_Models_SHA256 ON Models(SHA256);
CREATE INDEX RelationshipsReverse ON Relationships(SubID,Relation,ParentID);
CREATE VIEW SubjectPartMaterialChoices AS
SELECT s.ID AS SubjectID, s.SubjectKey, p.ID AS PartID, p.PartKey, p.Label AS PartLabel, sp.SortOrder AS PartOrder,
       m.ID AS MaterialID, m.MaterialKey, m.Label AS MaterialLabel, m.PromptPhrase, m.SortOrder AS MaterialOrder,
       g.ID AS GroupID, g.GroupKey, g.Label AS GroupLabel, g.SortOrder AS GroupOrder
FROM SubjectPartMaterialRelationships AS choice
JOIN SubjectPartRelationships AS sp USING (SubjectID, PartID)
JOIN ReferenceSubjects AS s ON s.ID = sp.SubjectID
JOIN Parts AS p ON p.ID = sp.PartID
JOIN Materials AS m ON m.ID = choice.MaterialID
JOIN MaterialGroups AS g ON g.ID = m.GroupID;
CREATE VIEW v_GenerationTabsByGroup AS
SELECT g.ID AS GroupID, g.GroupKey, g.Label AS GroupLabel, g.SortOrder AS GroupOrder,
       t.ID AS TabID, t.TabKey, t.TabName, link.SortOrder AS TabOrder, t.OperationMode
FROM TabGroupTabs AS link
JOIN TabGroups AS g ON g.ID = link.GroupID
JOIN Tabs AS t ON t.ID = link.TabID;
CREATE VIEW v_GenerationScenarioPresetModels AS
SELECT tab.GroupKey, tab.TabID, tab.TabKey, tab.TabName, s.ID AS ScenarioID,
       s.ScenarioName, s.ProfileKey, s.WorkflowKey, s.AdapterKey, s.OrderNo AS ScenarioOrder,
       s.IsEnabled, s.IsDefault, p.ID AS PresetID, p.PresetName, p.Family,
       m.ID AS ModelID, m.FileName AS ModelFile, m.Quantization,
       limits.MaxInputImages AS PresetMaxInputImages, limits.RestrictRoles AS PresetRestrictRoles
FROM v_GenerationTabsByGroup AS tab
LEFT JOIN Scenarios AS s ON s.TabID = tab.TabID
LEFT JOIN Presets AS p ON p.ID = s.PresetID
LEFT JOIN Models AS m ON m.ID = p.ModelID
LEFT JOIN PresetReferencePolicies AS limits ON limits.PresetID = p.ID;
CREATE VIEW v_GenerationReferencePoliciesByTabSubject AS
SELECT tab.GroupKey, tab.TabID, tab.TabKey, subject.ID AS SubjectID, subject.SubjectKey,
       policy.ID AS PolicyID, policy.PolicyKey, policy.AllowMultiple,
       policy.MaxInputImages AS PolicyMaxInputImages
FROM TabReferencePolicies AS link
JOIN v_GenerationTabsByGroup AS tab ON tab.TabID = link.TabID
JOIN ReferenceSubjects AS subject ON subject.ID = link.SubjectID
JOIN ReferencePolicies AS policy ON policy.ID = link.PolicyID;
CREATE VIEW v_GenerationAllowedReferenceRolesByTabSubject AS
SELECT p.TabID, p.TabKey, p.SubjectID, p.SubjectKey, p.PolicyID, p.PolicyKey,
       role.ID AS RoleID, role.RoleKey, allowed.SortOrder AS RoleOrder
FROM v_GenerationReferencePoliciesByTabSubject AS p
JOIN ReferencePolicyRoles AS allowed ON allowed.PolicyID = p.PolicyID
JOIN ReferenceRoles AS role ON role.ID = allowed.RoleID;
CREATE VIEW v_GenerationReferenceSlotsByTabSubject AS
SELECT p.TabID, p.TabKey, p.SubjectID, p.SubjectKey, p.PolicyID, p.PolicyKey,
       slot.SlotNo, role.ID AS RoleID, role.RoleKey, slot.IsPrimary, slot.IsFixed, slot.IsRequired
FROM v_GenerationReferencePoliciesByTabSubject AS p
JOIN ReferencePolicySlots AS slot ON slot.PolicyID = p.PolicyID
JOIN ReferenceRoles AS role ON role.ID = slot.RoleID;
CREATE VIEW v_GenerationExplicitReferenceRolesByPreset AS
SELECT p.ID AS PresetID, p.PresetName, p.Family, limits.RestrictRoles, role.ID AS RoleID, role.RoleKey
FROM PresetReferenceRoles AS allowed
JOIN PresetReferencePolicies AS limits ON limits.PresetID = allowed.PresetID
JOIN Presets AS p ON p.ID = allowed.PresetID
JOIN ReferenceRoles AS role ON role.ID = allowed.RoleID;
CREATE VIEW v_GenerationPresetResources AS
SELECT preset.ID AS PresetID, 'model' AS ResourceType, resource.ID AS ResourceID,
       resource.FileName, resource.Category, resource.DownloadUrl, NULL AS ModeKey, NULL AS SlotNo
FROM Presets AS preset
JOIN Models AS resource ON resource.ID = preset.ModelID
UNION ALL
SELECT preset.ID, 'vae', resource.ID, resource.FileName, resource.Category, resource.DownloadUrl, NULL, NULL
FROM Presets AS preset
JOIN Vae AS resource ON resource.ID = preset.VaeID
UNION ALL
SELECT link.PresetID, 'clip', resource.ID, resource.FileName, resource.Category, resource.DownloadUrl, NULL, link.SlotNo
FROM PresetClip AS link
JOIN Clip AS resource ON resource.ID = link.ClipID
UNION ALL
SELECT link.PresetID, 'lora', resource.ID, resource.FileName, resource.Category, resource.DownloadUrl, link.ModeKey, link.OrderNo
FROM PresetLora AS link
JOIN Lora AS resource ON resource.ID = link.LoraID;
CREATE VIEW v_GenerationScenarioPresetResources AS
SELECT scenario.GroupKey, scenario.TabID, scenario.TabKey, scenario.ScenarioID, scenario.ProfileKey,
       scenario.PresetID, resource.ResourceType, resource.ResourceID, resource.FileName, resource.Category,
       resource.DownloadUrl, resource.ModeKey, resource.SlotNo
FROM v_GenerationScenarioPresetModels AS scenario
JOIN v_GenerationPresetResources AS resource ON resource.PresetID = scenario.PresetID;
CREATE VIEW v_GenerationReferencePolicySlotCounts AS
SELECT PolicyID, count(*) AS ConfiguredInputs, sum(IsFixed) AS FixedInputs,
       sum(IsRequired) AS RequiredInputs, sum(IsPrimary) AS PrimaryInputs
FROM ReferencePolicySlots
GROUP BY PolicyID;
CREATE VIEW v_GenerationReferenceLimitsByTabSubjectScenario AS
SELECT policy.GroupKey, policy.TabID, policy.TabKey, policy.SubjectID, policy.SubjectKey,
       policy.PolicyID, policy.PolicyKey, policy.AllowMultiple,
       scenario.ID AS ScenarioID, scenario.ProfileKey, preset.ID AS PresetID, preset.ModelID,
       policy.PolicyMaxInputImages, limits.MaxInputImages AS PresetMaxInputImages,
       coalesce(limits.RestrictRoles, 0) AS RestrictRoles,
       CASE WHEN policy.PolicyMaxInputImages IS NULL THEN limits.MaxInputImages
            WHEN limits.MaxInputImages IS NULL THEN policy.PolicyMaxInputImages
            ELSE min(policy.PolicyMaxInputImages, limits.MaxInputImages) END AS CatalogMaxInputImages,
       coalesce(counts.ConfiguredInputs, 0) AS ConfiguredInputs, coalesce(counts.FixedInputs, 0) AS FixedInputs,
       coalesce(counts.RequiredInputs, 0) AS RequiredInputs, coalesce(counts.PrimaryInputs, 0) AS PrimaryInputs
FROM v_GenerationReferencePoliciesByTabSubject AS policy
LEFT JOIN Scenarios AS scenario ON scenario.TabID = policy.TabID AND scenario.IsEnabled = 1
LEFT JOIN Presets AS preset ON preset.ID = scenario.PresetID
LEFT JOIN PresetReferencePolicies AS limits ON limits.PresetID = preset.ID
LEFT JOIN v_GenerationReferencePolicySlotCounts AS counts ON counts.PolicyID = policy.PolicyID;
CREATE VIEW v_GenerationAllowedReferenceRolesByTabSubjectScenario AS
SELECT scope.TabID, scope.TabKey, scope.SubjectID, scope.SubjectKey, scope.ScenarioID,
       scope.ProfileKey, scope.PresetID, scope.ModelID, role.RoleID, role.RoleKey, role.RoleOrder
FROM v_GenerationReferenceLimitsByTabSubjectScenario AS scope
JOIN v_GenerationAllowedReferenceRolesByTabSubject AS role
  ON role.TabID = scope.TabID AND role.SubjectID = scope.SubjectID AND role.PolicyID = scope.PolicyID
WHERE scope.RestrictRoles = 0 OR EXISTS (
    SELECT 1 FROM PresetReferenceRoles AS link WHERE link.PresetID = scope.PresetID AND link.RoleID = role.RoleID
);
CREATE VIEW v_GenerationReferenceProvidersByTabSubject AS
SELECT role.TabID, role.TabKey, role.SubjectID, role.SubjectKey, role.RoleID, role.RoleKey,
       provider.ID AS ProviderID, provider.ProviderKey, provider.Label,
       provider.Note, provider.IsPrimary, provider.SortOrder
FROM v_GenerationAllowedReferenceRolesByTabSubject role
JOIN ReferenceMethodProviders provider ON provider.RoleID = role.RoleID;
CREATE VIEW v_GenerationReferenceMethodAdditionalNodes AS
SELECT method.ID AS MethodID, method.MethodKey, backend.ID AS BackendID, backend.BackendKey,
       node.ID AS NodeID, node.NodeClass, link.PurposeKey, link.IsRequired
FROM ReferenceMethodAdditionalNodeRelationships link
JOIN ReferenceMethods method ON method.ID = link.MethodID
JOIN BackendAdditionalNodeRelationships allowed ON allowed.BackendID = link.BackendID AND allowed.NodeID = link.NodeID
JOIN GenerationBackends backend ON backend.ID = allowed.BackendID
JOIN AdditionalNodes node ON node.ID = allowed.NodeID;
CREATE VIEW v_GenerationReferenceMethodLoras AS
SELECT method.ID AS MethodID, method.MethodKey, lora.ID AS LoraID, lora.FileName,
       link.SortOrder, link.ModelStrength, link.ClipStrength
FROM ReferenceMethodLoraRelationships link
JOIN ReferenceMethods method ON method.ID = link.MethodID
JOIN Lora lora ON lora.ID = link.LoraID;
CREATE VIEW v_TabOnlineModels AS SELECT t.TabKey,p.ProviderKey,m.ModelKey,m.Label,pm.ApiID,o.Operation,o.IsVisible,o.SortOrder,o.IsDefault FROM TabOnlineOperations l JOIN Tabs t ON t.ID=l.TabID JOIN OnlineOperations o ON o.ID=l.OperationID JOIN ProviderModels pm ON pm.ID=o.ProviderModelID JOIN OnlineProviders p ON p.ID=pm.ProviderID JOIN OnlineModels m ON m.ID=pm.ModelID;
CREATE VIEW CloudModelCatalogRows AS
                SELECT p.Provider, p.Scope, p.ExpiresAt, m.ModelID, m.Position, m.DefinitionJson, m.MaxInputImages
                FROM CloudProviders p LEFT JOIN CloudModels m USING (Provider);
CREATE VIEW TabHelpers AS SELECT t.EntityKey TabKey,h.EntityKey HelperKey,r.Enabled,r.Position
 FROM Relationships r JOIN Entities t ON r.ParentID=t.ID JOIN Entities h ON r.SubID=h.ID
 WHERE t.Kind='tab' AND h.Kind='helper' AND r.Relation='shows' AND r.Slot='';
