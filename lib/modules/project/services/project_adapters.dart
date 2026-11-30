import 'package:hive_flutter/hive_flutter.dart';
import '../models/project.dart';
import '../models/project_identification.dart';
import '../models/site_survey.dart';
import '../models/proposed_solution.dart';
import '../models/pricing_proposal.dart';
import '../models/gantt_task.dart';
import '../models/project_image.dart';
import '../models/project_document.dart';

/// Adaptateur Hive pour ProjectIdentification
class ProjectIdentificationAdapter extends TypeAdapter<ProjectIdentification> {
  @override
  final int typeId = 100;

  @override
  ProjectIdentification read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProjectIdentification.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, ProjectIdentification obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectIdentificationAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour ProjectDocument
class ProjectDocumentAdapter extends TypeAdapter<ProjectDocument> {
  @override
  final int typeId = 101;

  @override
  ProjectDocument read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProjectDocument.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, ProjectDocument obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectDocumentAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour ProjectImage
class ProjectImageAdapter extends TypeAdapter<ProjectImage> {
  @override
  final int typeId = 102;

  @override
  ProjectImage read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProjectImage.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, ProjectImage obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectImageAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour GanttTask
class GanttTaskAdapter extends TypeAdapter<GanttTask> {
  @override
  final int typeId = 103;

  @override
  GanttTask read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return GanttTask.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, GanttTask obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GanttTaskAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour PricingItem
class PricingItemAdapter extends TypeAdapter<PricingItem> {
  @override
  final int typeId = 104;

  @override
  PricingItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PricingItem.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, PricingItem obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PricingItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour PricingProposal
class PricingProposalAdapter extends TypeAdapter<PricingProposal> {
  @override
  final int typeId = 105;

  @override
  PricingProposal read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return PricingProposal.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, PricingProposal obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PricingProposalAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour ProposedSolution
class ProposedSolutionAdapter extends TypeAdapter<ProposedSolution> {
  @override
  final int typeId = 106;

  @override
  ProposedSolution read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ProposedSolution.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, ProposedSolution obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProposedSolutionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour SiteSurvey
class SiteSurveyAdapter extends TypeAdapter<SiteSurvey> {
  @override
  final int typeId = 107;

  @override
  SiteSurvey read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return SiteSurvey.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, SiteSurvey obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SiteSurveyAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Adaptateur Hive pour Project
class ProjectAdapter extends TypeAdapter<Project> {
  @override
  final int typeId = 108;

  @override
  Project read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return Project.fromJson(fields[0] as Map<String, dynamic>);
  }

  @override
  void write(BinaryWriter writer, Project obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.toJson());
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProjectAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

/// Enregistre tous les adaptateurs Hive pour le module Projet
void registerProjectAdapters() {
  if (!Hive.isAdapterRegistered(100)) {
    Hive.registerAdapter(ProjectIdentificationAdapter());
  }
  if (!Hive.isAdapterRegistered(101)) {
    Hive.registerAdapter(ProjectDocumentAdapter());
  }
  if (!Hive.isAdapterRegistered(102)) {
    Hive.registerAdapter(ProjectImageAdapter());
  }
  if (!Hive.isAdapterRegistered(103)) {
    Hive.registerAdapter(GanttTaskAdapter());
  }
  if (!Hive.isAdapterRegistered(104)) {
    Hive.registerAdapter(PricingItemAdapter());
  }
  if (!Hive.isAdapterRegistered(105)) {
    Hive.registerAdapter(PricingProposalAdapter());
  }
  if (!Hive.isAdapterRegistered(106)) {
    Hive.registerAdapter(ProposedSolutionAdapter());
  }
  if (!Hive.isAdapterRegistered(107)) {
    Hive.registerAdapter(SiteSurveyAdapter());
  }
  if (!Hive.isAdapterRegistered(108)) {
    Hive.registerAdapter(ProjectAdapter());
  }
}
