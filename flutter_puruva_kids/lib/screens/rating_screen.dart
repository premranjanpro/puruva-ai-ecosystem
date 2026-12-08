import 'package:flutter/material.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import 'home_screen.dart';

class RatingScreen extends StatefulWidget {
  final String username;
  const RatingScreen({super.key, required this.username});
  @override
  State<RatingScreen> createState()=>_RatingScreenState();
}
class _RatingScreenState extends State<RatingScreen> {
  int rating=5;
  @override
  Widget build(BuildContext context)=>PremiumScaffold(child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
    Text(AppText.get('rateCall'),style:const TextStyle(fontSize:34,fontWeight:FontWeight.w900)),
    const SizedBox(height:10),
    Text(widget.username,style:const TextStyle(color:Colors.white70)),
    const SizedBox(height:30),
    Row(mainAxisAlignment:MainAxisAlignment.center,children:List.generate(5,(i)=>IconButton(icon:Icon(i<rating?Icons.star:Icons.star_border,size:38,color:Colors.amber),onPressed:()=>setState(()=>rating=i+1)))),
    const SizedBox(height:18),
    const PremiumInput(label:'Comment optional'),
    const SizedBox(height:26),
    PremiumButton(text:AppText.get('submit'),onTap:()=>Navigator.pushAndRemoveUntil(context,MaterialPageRoute(builder:(_)=>const HomeScreen()),(_)=>false))
  ]));
}
