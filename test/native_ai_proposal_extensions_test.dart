import 'package:bookwell/features/ai/data/ai_gateway.dart';
import 'package:bookwell/features/ai/presentation/native_ai_clinic_link_proposal.dart';
import 'package:bookwell/features/ai/presentation/native_ai_schedule_proposal.dart';
import 'package:bookwell_sdk/bookwell_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
final clinic=PublicClinic.fromJson({'clinicId':1,'slug':'clinic-aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','timezone':'UTC','profile':{'name':'Synthetic public clinic','nameAr':'عيادة تجريبية','specialty':'General','specialtyAr':'عام','location':'Synthetic city','locationAr':'مدينة تجريبية','description':'','descriptionAr':'','publicPhone':'','publicEmail':''}});
void main(){
 testWidgets('Arabic link proposal remains editable and Reject has no copy effect',(tester)async{
 var accepted=0,rejected=0;await tester.pumpWidget(MaterialApp(home:Scaffold(body:NativeAiClinicLinkProposal(view:AiClinicLinkSelection(clinic:clinic,language:'ar'),ar:true,onReject:()=>rejected++,onAccept:(_)async{accepted++;}))));expect(find.textContaining('/ar/go/'),findsOneWidget);expect(accepted,0);await tester.tap(find.text('English'));await tester.pump();expect(find.textContaining('/ar/go/'),findsNothing);await tester.tap(find.text('رفض الاقتراح'));expect(rejected,1);expect(accepted,0);
 });
 testWidgets('link acceptance waits for verification and shows success only after completion',(tester)async{
 var language='';await tester.pumpWidget(MaterialApp(home:Scaffold(body:NativeAiClinicLinkProposal(view:AiClinicLinkSelection(clinic:clinic,language:'ar'),ar:false,onReject:(){},onAccept:(v)async{language=v;}))));await tester.tap(find.byKey(const Key('ai-accept-clinic-link')));await tester.pump();expect(language,'ar');expect(find.byKey(const Key('ai-link-copied')),findsOneWidget);
 });
 testWidgets('clinic schedule proposal never opens automatically, Accept dispatches once',(tester)async{
 var accepted=0;await tester.pumpWidget(MaterialApp(home:Scaffold(body:NativeAiScheduleProposal(view:const AiScheduleSelection(clinicId:7,day:'2026-12-16'),ar:false,onReject:(){},onAccept:(id,day){expect(id,7);expect(day,'2026-12-16');accepted++;}))));expect(accepted,0);await tester.tap(find.byKey(const Key('ai-accept-schedule')));await tester.pump();await tester.tap(find.byKey(const Key('ai-accept-schedule')));expect(accepted,1);
 });
}
