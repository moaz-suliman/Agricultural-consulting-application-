import 'package:flutter/material.dart';
import 'package:green_land/loginPage.dart';
import 'color.dart';
import 'signUp.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePage();
}

class _WelcomePage extends State<WelcomePage> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      
     
      home: Scaffold(
        appBar: AppBar(
          
          backgroundColor:  ColorApp.backgroundColor,
          title:Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Green',style: TextStyle(color: ColorApp.mainColor,fontWeight: FontWeight.bold,fontSize: 30)),
              SizedBox(width: 3),
              Icon(Icons.eco,color:ColorApp.mainColor,size: 44,),
              SizedBox(width: 3),
              Text('land',style: TextStyle(color: ColorApp.mainColor,fontWeight: FontWeight.bold,fontSize: 30)),           
            ],
          ),
        ),
        body: Container(
         
          color: ColorApp.backgroundColor,
          child: Center(
            child: ListView(
              shrinkWrap: true,           
              children: [
                Container(
                  margin: EdgeInsets.symmetric(vertical: 31),
                  child: Icon(Icons.eco_rounded,color: ColorApp.mainColor,size: 150,)
                  ),
                          // Enforce the width
                 Container(
                  padding: EdgeInsets.all(10),                
                  margin: EdgeInsets.symmetric(vertical: 33,horizontal: 70),
                  decoration: BoxDecoration(
                    color: ColorApp.mainColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    spreadRadius: 2,
                    blurRadius: 5,
                    offset: Offset(0, 3),
                  ),
                    ]
                  ),
                      child:  Builder(
                      builder: (context) => MaterialButton(
                      onPressed: () {
                      Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => LoginPage()),
                        );
                      },
                      child: Text('تسجيل الدخول',style: TextStyle(fontSize: 33,color: ColorApp.backgroundColor,fontWeight: FontWeight.bold),),
                        ),
                        ),

               
              ),
                
                 Container(
                  padding: EdgeInsets.all(10),
                  margin: EdgeInsets.symmetric(vertical: 33,horizontal: 70),
                  decoration: BoxDecoration(
                    color: ColorApp.mainColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    spreadRadius: 2,
                    blurRadius: 5,
                    offset: Offset(0, 3),
                  ),
                    ]
                  ),
                  child:   Builder(
                      builder: (context) => MaterialButton(
                      onPressed: () {
                      Navigator.of(context).push(
                      MaterialPageRoute(builder: (context) => SignUp()),
                        );
                      },
                      child: Text('انشاء حساب',style: TextStyle(fontSize: 33,color: ColorApp.backgroundColor,fontWeight: FontWeight.bold),),
                        ),
                        ),

                ),
            
              ],
            ),
          ),
        ),

      ),
    );
  }
}